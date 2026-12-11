import SwiftUI
import WebKit

/// Design „Module“: Jeder Direktlink steht als eigenes Modul in der Seitenleiste der Lehrer-App.
/// Ein geöffneter Dienst erscheint rechts neben der Seitenleiste – wie jedes andere Modul.
/// Die Seiten bleiben geladen, wenn man zu einem anderen Modul wechselt.
struct ModulesView: View {
    @EnvironmentObject private var app: AppModel
    @AppStorage(AppDesign.key) private var design = AppDesign.standard.rawValue

    var body: some View {
        ZStack(alignment: .topLeading) {
            WebViewContainer(webView: app.mainWeb.webView)
                #if os(iOS)
                .ignoresSafeArea(.container, edges: [.horizontal, .bottom])
                #endif
            let inset = app.sidebarInset
            ForEach(app.tabs) { tab in
                let visible = app.selected === tab
                BrowserView(model: tab, close: { app.close(tab) },
                            onHome: inset > 0 ? nil : { app.showApp() },
                            tint: app.accent, heading: app.heading(for: tab))
                    .background(Color.panelBackground.ignoresSafeArea())
                    .padding(.leading, inset)
                    .opacity(visible ? 1 : 0)
                    .allowsHitTesting(visible)
                    .disabled(!visible)
                    #if os(iOS)
                    .ignoresSafeArea(.container, edges: [.bottom])
                    #endif
            }
        }
        .animation(.easeOut(duration: 0.15), value: app.selected?.id)
        .confirmationDialog("Darstellung der App", isPresented: $app.showDesignMenu, titleVisibility: .visible) {
            ForEach(AppDesign.allCases) { d in
                Button(d.title) { design = d.rawValue }
            }
            Button("Lehrer-App neu laden") { app.mainWeb.reload() }
            Button("Alle Dienste schließen", role: .destructive) { app.closeAll() }
            Button("Gespeicherte Anmeldedaten löschen", role: .destructive) { CredentialStore.deleteAll() }
            Button("Abbrechen", role: .cancel) {}
        }
    }
}

/// Nachrichten der Lehrer-App an die native App (nur im Design „Module“ genutzt):
/// {ql: "<id>"} Direktlink öffnen, {ql, url} Unterseite des Dienstes öffnen, {app: 1} zurück zur Lehrer-App, {side: <Breite>} Seitenleiste.
final class NavBridge: NSObject, WKScriptMessageHandler {
    static let shared = NavBridge()
    static let handlerName = "schulappNav"

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        MainActor.assumeIsolated {
            let app = AppModel.shared
            if let id = body["ql"] as? String {
                if id == "sm", let section = body["sec"] as? String, let key = body["key"] as? String {
                    app.openSchulmanager(section: section, key: key)
                } else if let u = body["url"] as? String, let url = URL(string: u) {
                    // Unterseite eines Dienstes (z. B. edoop: Noten, Zeugnisse, Beobachtungen) im Tab des Dienstes.
                    app.openInApp(url)
                } else {
                    app.open(linkID: id)
                }
            } else if body["menu"] != nil {
                app.showDesignMenu = true
            } else if body["app"] != nil {
                app.showApp()
            } else if let side = body["side"] as? NSNumber {
                var width = CGFloat(truncating: side)
                #if os(macOS)
                width *= app.mainWeb.webView.magnification
                #endif
                if abs(app.sidebarInset - width) > 0.5 { app.sidebarInset = max(0, width) }
            }
        }
    }
}
