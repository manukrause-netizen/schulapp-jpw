import Combine
import WebKit

/// Hält die Haupt-WebView (damit ihr Zustand nie verloren geht) und den geöffneten In-App-Browser.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    let mainWeb = MainWebController()

    /// Der gerade angezeigte In-App-Browser. Er erscheint im selben Fenster über der Lehrer-App
    /// (iPad/iPhone: Vollbild, Mac: im Hauptfenster), „Fertig“ führt zurück.
    @Published var browser: BrowserModel?

    private init() {}

    /// Öffnet eine Internetseite im In-App-Browser.
    func openInApp(_ url: URL) {
        if let browser {
            // Es ist schon eine Seite offen: dort weiterblättern statt ein weiteres Fenster zu öffnen.
            browser.webView.load(URLRequest(url: url))
            return
        }
        present(BrowserModel(url: url))
    }

    /// Zeigt einen In-App-Browser im Hauptfenster an.
    func present(_ model: BrowserModel) {
        model.onClose = { [weak self, weak model] in
            guard let self, let model else { return }
            self.closeBrowser(model)
        }
        browser = model
    }

    func closeBrowser(_ model: BrowserModel) {
        guard browser === model else { return }
        model.webView.stopLoading()
        browser = nil
    }
}
