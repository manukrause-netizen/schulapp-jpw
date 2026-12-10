import Combine
import WebKit

/// Hält die Haupt-WebView (damit ihr Zustand nie verloren geht) und die geöffneten Tabs.
/// Tab „SchulApp“ ist immer da (selected == nil); jede geöffnete Seite bleibt als eigener Tab geladen.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    let mainWeb = MainWebController()

    /// Geöffnete Seiten (Schulmanager, Mail, Moodle …) in der Reihenfolge der Tableiste.
    @Published private(set) var tabs: [BrowserModel] = []
    /// Angezeigter Tab. nil = die Lehrer-App.
    @Published private(set) var selected: BrowserModel?

    private init() {}

    /// Öffnet eine Internetseite. Ist derselbe Dienst schon als Tab offen, wird dieser Tab genutzt.
    func openInApp(_ url: URL) {
        let host = url.host?.lowercased()
        if let host, let tab = tabs.first(where: { $0.webView.url?.host?.lowercased() == host }) {
            tab.webView.load(URLRequest(url: url))
            selected = tab
            return
        }
        present(BrowserModel(url: url))
    }

    /// Fügt einen neuen Tab hinzu und zeigt ihn an.
    func present(_ model: BrowserModel) {
        model.onClose = { [weak self, weak model] in
            guard let self, let model else { return }
            self.close(model)
        }
        tabs.append(model)
        selected = model
    }

    func select(_ model: BrowserModel) {
        if tabs.contains(where: { $0 === model }) { selected = model }
    }

    /// Zurück zur Lehrer-App; die Tabs bleiben geladen.
    func showApp() {
        selected = nil
    }

    /// Schließt einen Tab.
    func close(_ model: BrowserModel) {
        guard let index = tabs.firstIndex(where: { $0 === model }) else { return }
        model.webView.stopLoading()
        tabs.remove(at: index)
        if selected === model { selected = nil }
    }
}
