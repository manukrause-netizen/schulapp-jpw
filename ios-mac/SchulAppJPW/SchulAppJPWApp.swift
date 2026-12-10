import SwiftUI

/// Einstiegspunkt der nativen SchulApp JPW (iPad, iPhone und Mac).
/// Die Lehrer-App (index.html) ist in die App eingebaut und läuft in einer WKWebView.
@main
struct SchulAppJPWApp: App {
    @StateObject private var app = AppModel.shared

    var body: some Scene {
        #if os(macOS)
        // Auf dem Mac genau ein Hauptfenster – zwei Fenster würden sich die Daten gegenseitig überschreiben.
        Window("SchulApp JPW", id: "main") {
            MainView()
                .environmentObject(app)
                .frame(minWidth: 820, minHeight: 560)
        }
        .defaultSize(width: 1280, height: 860)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .toolbar) {
                Button("Lehrer-App neu laden") { app.mainWeb.reload() }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
            }
        }
        #else
        WindowGroup {
            MainView()
                .environmentObject(app)
        }
        #endif
    }
}

/// Hauptansicht: die eingebaute Lehrer-App über die ganze Fläche.
struct MainView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        #if os(iOS)
        WebViewContainer(webView: app.mainWeb.webView)
            .ignoresSafeArea()
            .fullScreenCover(item: $app.browser) { model in
                BrowserView(model: model) { app.closeBrowser(model) }
            }
        #else
        // Mac: Direktlinks öffnen im selben Fenster über der Lehrer-App (keine neuen Fenster).
        ZStack {
            WebViewContainer(webView: app.mainWeb.webView)
            if let browser = app.browser {
                BrowserView(model: browser) { app.closeBrowser(browser) }
                    .background(Color(nsColor: .windowBackgroundColor))
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: app.browser != nil)
        #endif
    }
}
