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

/// Hauptansicht: Lehrer-App und geöffnete Seiten als Tabs im selben Fenster.
/// Alle Tabs bleiben geladen, auch wenn gerade ein anderer angezeigt wird.
struct MainView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 0) {
            if !app.tabs.isEmpty {
                TabStrip()
                Divider()
            }
            ZStack {
                WebViewContainer(webView: app.mainWeb.webView)
                    .opacity(app.selected == nil ? 1 : 0)
                    .disabled(app.selected != nil)
                ForEach(app.tabs) { tab in
                    BrowserView(model: tab) { app.close(tab) }
                        .opacity(app.selected === tab ? 1 : 0)
                        .disabled(app.selected !== tab)
                }
            }
            #if os(iOS)
            // Ohne Tableiste nutzt die Lehrer-App die ganze Fläche (sie beachtet die Ränder selbst).
            .ignoresSafeArea(.container, edges: app.tabs.isEmpty ? .all : [.horizontal, .bottom])
            #endif
        }
        // Anmeldungen der Schul-Dienste sichern, bevor die App in den Hintergrund geht.
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { SessionKeeper.persist() }
        }
    }
}
