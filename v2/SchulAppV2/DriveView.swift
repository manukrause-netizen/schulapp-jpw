import SwiftUI
import WebKit

/// ByCS-Drive in der App: Anmeldung bleibt erhalten, „Austeilen“ startet das Austeiltool aus Version 1.
@MainActor
final class DriveBrowser: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    static let shared = DriveBrowser()
    static let start = URL(string: "https://7743.drive.bycs.de/files/spaces/personal/")!

    let webView: WKWebView
    @Published var kannZurueck = false
    @Published var kannVor = false
    @Published var laedt = false
    @Published var titel = "ByCS-Drive"
    private var geladen = false

    /// Code des Austeiltools (früher das Lesezeichen „Austeilen“), liegt als Austeiltool.js in der App.
    static let austeilSkript: String? = {
        guard let url = Bundle.main.url(forResource: "Austeiltool", withExtension: "js") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }()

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

    func ladeStart() {
        guard !geladen else { return }
        geladen = true
        webView.load(URLRequest(url: Self.start))
    }

    func heim() { webView.load(URLRequest(url: Self.start)) }

    func austeilen() {
        guard let skript = Self.austeilSkript else { return }
        webView.evaluateJavaScript(skript) { _, _ in }
    }

    /// Anmeldetoken der Drive-Seite (für das Korrigieren), nil wenn nicht angemeldet.
    func token() async -> String? {
        let js = "(()=>{const k=Object.keys(sessionStorage).find(e=>e.startsWith('oc_oAuth.user'));return k?JSON.parse(sessionStorage.getItem(k)).access_token:null})()"
        return try? await webView.evaluateJavaScript(js) as? String
    }

    private func aktualisieren() {
        kannZurueck = webView.canGoBack
        kannVor = webView.canGoForward
        laedt = webView.isLoading
        titel = webView.title?.isEmpty == false ? webView.title! : "ByCS-Drive"
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { aktualisieren() }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { aktualisieren() }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { aktualisieren() }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { aktualisieren() }

    // MARK: WKUIDelegate

    /// Neue Fenster (z. B. Anmeldung) im selben Fenster öffnen.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url { webView.load(URLRequest(url: url)) }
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
}

/// Einfache Hinweis- und Rückfragefenster für Webseiten (alert/confirm).
@MainActor
enum Hinweis {
    static func zeige(_ text: String, abbrechen: Bool, fertig: @escaping (Bool) -> Void) {
        #if os(macOS)
        let a = NSAlert()
        a.messageText = text
        a.addButton(withTitle: "OK")
        if abbrechen { a.addButton(withTitle: "Abbrechen") }
        fertig(a.runModal() == .alertFirstButtonReturn)
        #else
        let a = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in fertig(true) })
        if abbrechen { a.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in fertig(false) }) }
        let szene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var vc = szene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let p = vc?.presentedViewController { vc = p }
        if let vc { vc.present(a, animated: true) } else { fertig(false) }
        #endif
    }
}

#if os(macOS)
struct DriveWebView: NSViewRepresentable {
    let browser: DriveBrowser
    func makeNSView(context: Context) -> WKWebView { browser.webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#else
struct DriveWebView: UIViewRepresentable {
    let browser: DriveBrowser
    func makeUIView(context: Context) -> WKWebView { browser.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#endif

struct DriveView: View {
    @ObservedObject private var browser = DriveBrowser.shared
    @State private var korrigieren = false

    var body: some View {
        DriveWebView(browser: browser)
            .onAppear { browser.ladeStart() }
            .navigationTitle("ByCS-Drive")
            .toolbar {
                ToolbarItemGroup(placement: .navigation) {
                    Button { browser.webView.goBack() } label: { Label("Zurück", systemImage: "chevron.left") }
                        .disabled(!browser.kannZurueck)
                    Button { browser.webView.goForward() } label: { Label("Vor", systemImage: "chevron.right") }
                        .disabled(!browser.kannVor)
                }
                ToolbarItemGroup {
                    Button { browser.heim() } label: { Label("Mein Drive", systemImage: "house") }
                    Button { browser.webView.reload() } label: { Label("Neu laden", systemImage: "arrow.clockwise") }
                    Button { browser.austeilen() } label: {
                        Label("Austeilen", systemImage: "square.and.arrow.up.on.square")
                    }
                    .help("Austeiltool öffnen: Ordner anlegen, Dateien austeilen, Abgaben prüfen")
                    Button { korrigieren = true } label: {
                        Label("Korrigieren", systemImage: "pencil.and.scribble")
                    }
                    .help("Abgaben der Schüler nacheinander in der App korrigieren")
                }
            }
            #if os(macOS)
            .sheet(isPresented: $korrigieren) { KorrekturView() }
            #else
            .fullScreenCover(isPresented: $korrigieren) { KorrekturView() }
            #endif
    }
}
