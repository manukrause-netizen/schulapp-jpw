import SwiftUI
import WebKit

/// Schulmanager Online in der App (statt im Browser). Die Anmeldung bleibt auf diesem Gerät erhalten,
/// die App liest keine Inhalte aus der Seite und speichert keine Zugangsdaten.
@MainActor
final class SchulmanagerBrowser: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    static let shared = SchulmanagerBrowser()
    static let start = URL(string: "https://login.schulmanager-online.de/#/dashboard")!

    let webView: WKWebView
    @Published var kannZurueck = false
    @Published var kannVor = false
    @Published var fehler: String?
    private var geladen = false
    private var downloads: [WKDownload: URL] = [:]

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = "Version/18.0 Safari/605.1.15"
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
    }

    /// Gehört die Adresse zum Schulmanager (nur https)?
    nonisolated static func istSchulmanager(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let h = url.host?.lowercased() else { return false }
        return h == "schulmanager-online.de" || h.hasSuffix(".schulmanager-online.de")
    }

    func ladeStart() {
        guard !geladen else { return }
        oeffne(Self.start)
    }

    func oeffne(_ url: URL) {
        geladen = true
        fehler = nil
        webView.load(URLRequest(url: url))
    }

    func neuLaden() {
        fehler = nil
        if webView.url == nil { oeffne(Self.start) } else { webView.reload() }
    }

    private func aktualisieren() {
        kannZurueck = webView.canGoBack
        kannVor = webView.canGoForward
    }

    private func gescheitert(_ error: Error) {
        aktualisieren()
        let e = error as NSError
        // Abgebrochen (neue Seite gewählt) oder als Download übernommen: kein Fehler.
        if e.code == NSURLErrorCancelled || (e.domain == "WebKitErrorDomain" && e.code == 102) { return }
        fehler = error.localizedDescription
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { aktualisieren() }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { fehler = nil; aktualisieren() }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { gescheitert(error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { gescheitert(error) }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(navigationAction.shouldPerformDownload ? .download : .allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let anhang = (navigationResponse.response as? HTTPURLResponse)?
            .value(forHTTPHeaderField: "Content-Disposition")?.lowercased().hasPrefix("attachment") ?? false
        decisionHandler(anhang || !navigationResponse.canShowMIMEType ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = self }

    // MARK: WKDownloadDelegate (Elternbriefe, Anhänge)

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let ordner = ExportOrdner.ordner.appendingPathComponent("Schulmanager", isDirectory: true)
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        let ziel = ordner.appendingPathComponent(suggestedFilename.isEmpty ? "Datei" : suggestedFilename)
        try? FileManager.default.removeItem(at: ziel)
        downloads[download] = ziel
        completionHandler(ziel)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let datei = downloads.removeValue(forKey: download) else { return }
        MailBrowser.anhangWeitergeben(datei)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloads.removeValue(forKey: download)
        Hinweis.zeige("Die Datei konnte nicht geladen werden.", abbrechen: false) { _ in }
    }

    // MARK: WKUIDelegate

    /// Neue Fenster: Schulmanager-Seiten hier, fremde Seiten im Browser.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            if Self.istSchulmanager(url) || url.scheme == "blob" {
                webView.load(URLRequest(url: url))
            } else if ["http", "https", "mailto", "tel"].contains(url.scheme ?? "") {
                MailBrowser.extern(url)
            }
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        Hinweis.zeige(message, abbrechen: false) { _ in completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        Hinweis.zeige(message, abbrechen: true, fertig: completionHandler)
    }

    #if os(macOS)
    /// Dateien anhängen (am iPad bringt WebKit die Auswahl selbst mit).
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        completionHandler(panel.runModal() == .OK ? panel.urls : nil)
    }
    #endif
}

#if os(macOS)
private struct SchulmanagerWebView: NSViewRepresentable {
    let browser: SchulmanagerBrowser
    func makeNSView(context: Context) -> WKWebView { browser.webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#else
private struct SchulmanagerWebView: UIViewRepresentable {
    let browser: SchulmanagerBrowser
    func makeUIView(context: Context) -> WKWebView { browser.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#endif

struct SchulmanagerView: View {
    @ObservedObject private var browser = SchulmanagerBrowser.shared

    var body: some View {
        SchulmanagerWebView(browser: browser)
            .overlay {
                if let f = browser.fehler {
                    ContentUnavailableView {
                        Label("Schulmanager nicht erreichbar", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(f)
                    } actions: {
                        Button("Erneut versuchen") { browser.neuLaden() }.buttonStyle(.borderedProminent)
                    }
                    .background(Palette.grund)
                }
            }
            .onAppear { browser.ladeStart() }
            .navigationTitle("Schulmanager")
            .toolbar {
                ToolbarItemGroup(placement: .navigation) {
                    Button { browser.webView.goBack() } label: { Label("Zurück", systemImage: "chevron.left") }
                        .disabled(!browser.kannZurueck)
                    Button { browser.webView.goForward() } label: { Label("Vor", systemImage: "chevron.right") }
                        .disabled(!browser.kannVor)
                }
                ToolbarItemGroup {
                    Button { browser.oeffne(SchulmanagerBrowser.start) } label: { Label("Startseite", systemImage: "house") }
                    Button { browser.neuLaden() } label: { Label("Neu laden", systemImage: "arrow.clockwise") }
                }
            }
    }
}
