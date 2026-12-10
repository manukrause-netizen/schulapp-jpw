import SwiftUI
#if os(macOS)
import AppKit
#endif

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
                Divider()
                DesignPicker()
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
    @AppStorage(AppDesign.key) private var design = AppDesign.standard.rawValue

    var body: some View {
        Group {
            switch AppDesign(rawValue: design) ?? AppDesign.standard {
            case .modules: ModulesView()
            case .modern: ModernView()
            case .classic: ClassicView()
            }
        }
        .onChange(of: design) { _, _ in app.syncNav() }
        // Immer hell: passt zu den hellen Seiten von Schulmanager, ByCS usw.
        .preferredColorScheme(.light)
        #if os(macOS)
        .onAppear { NSApp.appearance = NSAppearance(named: .aqua) }
        #endif
        // Anmeldungen der Schul-Dienste sichern, bevor die App in den Hintergrund geht.
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { SessionKeeper.persist() }
        }
    }
}

/// Klassisches Design: Leiste mit Direktlinks oben, geöffnete Seiten als Tabs im ganzen Fenster.
struct ClassicView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        VStack(spacing: 0) {
            // Direktlinks immer oben, in jedem Modul.
            TabStrip()
            Divider()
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
            // Unten und seitlich bis an den Rand; die Lehrer-App beachtet die Ränder selbst.
            .ignoresSafeArea(.container, edges: [.horizontal, .bottom])
            #endif
        }
    }
}
