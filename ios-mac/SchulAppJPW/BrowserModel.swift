import Combine
import Foundation
import WebKit

/// Ein In-App-Browser für Schulmanager, Mail, Moodle usw.
/// Anmeldungen bleiben gespeichert, weil alle WebViews denselben Datenspeicher nutzen.
@MainActor
final class BrowserModel: NSObject, ObservableObject, Identifiable, WKNavigationDelegate, WKUIDelegate {
    let webView: WKWebView

    @Published private(set) var title = ""
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false
    @Published private(set) var isLoading = false
    @Published private(set) var progress = 0.0
    @Published private(set) var url: URL?
    /// Ungelesene Nachrichten laut Seitentitel, z. B. „(3) Posteingang“ – nil, wenn keine Zahl.
    @Published private(set) var unread: Int?
    /// Neue Aktivität ohne Zahl (Messenger zeigt dann nur „*“ im Titel) – roter Punkt am Tab.
    @Published private(set) var hasActivity = false
    /// Meldet geänderte Zähler an die App (Dock-Abzeichen auf dem Mac).
    var onUnreadChange: (() -> Void)?

    /// Direktlink, zu dem diese Seite gehört (Schnellzugriff-ID), sonst nil.
    var linkID: String?

    /// Wird aufgerufen, wenn die Seite ihr Fenster schließt (window.close()) – schließt den Tab.
    var onClose: (() -> Void)?

    private let downloads = DownloadHandler()
    private var observations: [NSKeyValueObservation] = []

    init(webView: WKWebView) {
        self.webView = webView
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        downloads.webView = webView
        #if DEBUG
        webView.isInspectable = true
        #endif
        observations = [
            webView.observe(\.title, options: [.initial, .new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.updateTitle(view.title ?? "") }
            },
            webView.observe(\.canGoBack, options: [.initial, .new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.canGoBack = view.canGoBack }
            },
            webView.observe(\.canGoForward, options: [.initial, .new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.canGoForward = view.canGoForward }
            },
            webView.observe(\.isLoading, options: [.initial, .new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.isLoading = view.isLoading }
            },
            webView.observe(\.url, options: [.initial, .new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.url = view.url }
            },
            webView.observe(\.estimatedProgress, options: [.initial, .new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.progress = view.estimatedProgress }
            }
        ]
    }

    /// Zahl, die die Seite selbst meldet (UnreadWatcher), falls der Titel keine enthält.
    private var pageUnread: Int?

    private func updateTitle(_ newTitle: String) {
        title = newTitle
        refreshUnread()
    }

    func setPageUnread(_ value: Int?) {
        pageUnread = value
        refreshUnread()
    }

    private func refreshUnread() {
        var count = Self.unreadCount(in: title) ?? pageUnread
        if let c = count, c <= 0 { count = nil }
        let activity = count == nil && Self.hasActivityMarker(in: title)
        if count != unread || activity != hasActivity {
            unread = count
            hasActivity = activity
            onUnreadChange?()
        }
    }

    /// Erkennt ein einzelnes „*“ im Titel, z. B. „Element *“ oder „* | Element“.
    static func hasActivityMarker(in title: String) -> Bool {
        title.range(of: #"(^|[\s\[])\*($|[\s\]|])"#, options: .regularExpression) != nil
    }

    /// Liest die Zahl ungelesener Nachrichten aus dem Seitentitel.
    /// Erkennt „(3) Posteingang“, „Posteingang (3)“ und „Element [3]“.
    static func unreadCount(in title: String) -> Int? {
        let patterns = [#"^\s*\((\d{1,4})\)"#, #"\((\d{1,4})\)\s*$"#, #"\[(\d{1,4})\]"#]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)),
                  let range = Range(match.range(at: 1), in: title),
                  let value = Int(title[range]) else { continue }
            return value > 0 ? value : nil
        }
        return nil
    }

    convenience init(url: URL) {
        let view = WKWebView(frame: .zero, configuration: WebConfig.base())
        self.init(webView: view)
        view.load(URLRequest(url: url))
    }

    /// Symbol und Farbe des Dienstes für die Leiste.
    var icon: ServiceIcon { ServiceIcon.forURL(url) }

    var displayTitle: String {
        if !title.isEmpty { return title }
        return webView.url?.host ?? "Wird geladen …"
    }

    /// Ist gerade ByCS-Drive offen? Dann zeigt die Leiste den Knopf „Austeilen“.
    var isDrive: Bool { AustTool.isDrive(url) }

    /// Startet das Austeiltool in ByCS-Drive (wie früher das Lesezeichen; nochmal tippen schließt es).
    func runAusteilen() {
        guard let script = AustTool.script else {
            WebDialogs.alert("Das Austeiltool wurde in dieser App-Version nicht gefunden.", in: webView) {}
            return
        }
        webView.evaluateJavaScript(script) { _, _ in }
    }

    func openCurrentPageInSafari() {
        guard let url = webView.url, url.scheme == "https" || url.scheme == "http" else { return }
        Platform.openInSafari(url)
    }

    /// Fenster, die diese Seite selbst öffnet (z. B. Anmeldung), werden ein eigener Tab.
    /// Neues Fenster einer Seite (z. B. Anmeldung, Anhang): gehört zum selben Modul wie die Seite selbst,
    /// solange es nicht eindeutig zu einem anderen Direktlink gehört.
    private func presentChild(_ model: BrowserModel) {
        AppModel.shared.present(model, parentLinkID: linkID)
    }

    /// Meldet abgeschlossene Seitenwechsel an die App (Zuordnung zum Modul nachholen).
    var onNavigate: (() -> Void)?

    // MARK: Navigation

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        switch LinkPolicy.route(url) {
        case .safari(let target) where isMainFrame:
            Platform.openInSafari(target)
            decisionHandler(.cancel)
        case .system(let target):
            Platform.openExternally(target)
            decisionHandler(.cancel)
        case .app:
            decisionHandler(.cancel)
        default:
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = downloads
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = downloads
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        // 102: Laden abgebrochen, weil der Link woanders geöffnet wird; 204: von einem Plug-in übernommen.
        if ns.domain == "WebKitErrorDomain" && (ns.code == 102 || ns.code == 204) { return }
        webView.loadHTMLString(WebConfig.errorPage(ns.localizedDescription), baseURL: nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        SessionKeeper.persist()
        onNavigate?()
        if let label = pendingMenuLabel { runMenuClick(label) }
    }

    // MARK: Bereich im Schulmanager öffnen

    /// Menüpunkt, der nach dem Laden angetippt werden soll (z. B. „Fehlzeiten“).
    private var pendingMenuLabel: String?

    /// Öffnet einen Bereich einer Web-App über ihren Menüpunkt: Startseite laden, dann den
    /// Eintrag mit genau diesem Namen antippen. So braucht die App keine internen Adressen zu kennen.
    func openMenuItem(_ label: String, start: URL, load: Bool = true) {
        pendingMenuLabel = label
        if load { webView.load(URLRequest(url: start)) }
        runMenuClick(label)
    }

    private func runMenuClick(_ label: String) {
        guard let data = try? JSONSerialization.data(withJSONObject: [label]),
              let json = String(data: data, encoding: .utf8) else { return }
        let script = """
        (function(label){var t0=Date.now();
          function norm(t){return (t||'').replace(/\\s+/g,' ').trim()}
          function find(){var sels=['a','button','[role=menuitem]','[role=button]'];
            for(var k=0;k<sels.length;k++){var els=document.querySelectorAll(sels[k]);
              for(var i=0;i<els.length;i++){if(norm(els[i].textContent)===label)return els[i]}}return null}
          function tick(){var e=find();if(e){e.click();return}if(Date.now()-t0<15000)setTimeout(tick,300)}
          setTimeout(tick,200)})(\(json)[0])
        """
        webView.evaluateJavaScript(script) { [weak self] _, _ in
            MainActor.assumeIsolated {
                // Nach einem vollständigen Laden einmal erledigt.
                if self?.webView.isLoading == false { self?.pendingMenuLabel = nil }
            }
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    // MARK: Neue Fenster

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        switch LinkPolicy.route(url) {
        case .safari(let target):
            Platform.openInSafari(target)
            return nil
        case .system(let target):
            Platform.openExternally(target)
            return nil
        case .app:
            return nil
        case .inApp, .inline:
            let model = BrowserModel(webView: WKWebView(frame: .zero, configuration: configuration))
            presentChild(model)
            return model.webView
        }
    }

    func webViewDidClose(_ webView: WKWebView) {
        onClose?()
    }

    // MARK: Dialoge

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        WebDialogs.alert(message, in: webView, done: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        WebDialogs.confirm(message, in: webView, done: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        WebDialogs.prompt(prompt, defaultText: defaultText, in: webView, done: completionHandler)
    }

    #if os(macOS)
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        WebDialogs.openPanel(parameters, in: webView, done: completionHandler)
    }
    #endif
}
