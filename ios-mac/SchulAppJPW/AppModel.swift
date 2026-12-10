import Combine
import WebKit
#if os(macOS)
import AppKit
#endif

/// Hält die Haupt-WebView (damit ihr Zustand nie verloren geht) und die geöffneten In-App-Browser.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    let mainWeb = MainWebController()

    #if os(iOS)
    /// Der gerade angezeigte In-App-Browser (Vollbild mit „Fertig“).
    @Published var browser: BrowserModel?
    #else
    private var windows: [ObjectIdentifier: BrowserWindowController] = [:]
    #endif

    private init() {}

    /// Öffnet eine Internetseite im In-App-Browser.
    func openInApp(_ url: URL) {
        present(BrowserModel(url: url))
    }

    /// Zeigt einen In-App-Browser an (iPad/iPhone: Vollbild, Mac: eigenes Fenster).
    func present(_ model: BrowserModel) {
        #if os(iOS)
        model.onClose = { [weak self, weak model] in
            guard let self, let model else { return }
            self.closeBrowser(model)
        }
        browser = model
        #else
        let controller = BrowserWindowController(model: model)
        let key = ObjectIdentifier(controller)
        windows[key] = controller
        controller.onClose = { [weak self] in self?.windows[key] = nil }
        model.onClose = { [weak controller] in controller?.close() }
        controller.showWindow(nil)
        #endif
    }

    #if os(iOS)
    func closeBrowser(_ model: BrowserModel) {
        if browser === model { browser = nil }
    }
    #endif
}
