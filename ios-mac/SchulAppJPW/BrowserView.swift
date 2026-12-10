import SwiftUI
import WebKit
#if os(macOS)
import AppKit
#endif

/// Oberfläche des In-App-Browsers: „Fertig“, Vor/Zurück, Neu laden, In Safari öffnen.
struct BrowserView: View {
    @ObservedObject var model: BrowserModel
    let close: () -> Void

    var body: some View {
        #if os(iOS)
        NavigationStack {
            WebViewContainer(webView: model.webView)
                .overlay(alignment: .top) { progressBar }
                .navigationTitle(model.displayTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Fertig", action: close).fontWeight(.semibold)
                    }
                    ToolbarItemGroup(placement: .bottomBar) {
                        backButton
                        Spacer()
                        forwardButton
                        Spacer()
                        reloadButton
                        Spacer()
                        safariButton
                    }
                }
        }
        .fullScreenCover(item: $model.child) { child in
            BrowserView(model: child) { model.child = nil }
        }
        #else
        WebViewContainer(webView: model.webView)
            .overlay(alignment: .top) { progressBar }
            .frame(minWidth: 600, minHeight: 400)
            .navigationTitle(model.displayTitle)
            .toolbar {
                ToolbarItemGroup(placement: .navigation) {
                    backButton
                    forwardButton
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    reloadButton
                    safariButton
                }
            }
        #endif
    }

    @ViewBuilder private var progressBar: some View {
        if model.isLoading {
            ProgressView(value: model.progress)
                .progressViewStyle(.linear)
        }
    }

    private var backButton: some View {
        Button { model.webView.goBack() } label: { Label("Zurück", systemImage: "chevron.backward") }
            .disabled(!model.canGoBack)
            .keyboardShortcut("[", modifiers: .command)
    }

    private var forwardButton: some View {
        Button { model.webView.goForward() } label: { Label("Vor", systemImage: "chevron.forward") }
            .disabled(!model.canGoForward)
            .keyboardShortcut("]", modifiers: .command)
    }

    private var reloadButton: some View {
        Button {
            if model.isLoading { model.webView.stopLoading() } else { model.webView.reload() }
        } label: {
            Label(model.isLoading ? "Stopp" : "Neu laden",
                  systemImage: model.isLoading ? "xmark" : "arrow.clockwise")
        }
        .keyboardShortcut("r", modifiers: .command)
    }

    private var safariButton: some View {
        Button { model.openCurrentPageInSafari() } label: { Label("In Safari öffnen", systemImage: "safari") }
    }
}

#if os(macOS)
/// Eigenes Fenster für den In-App-Browser auf dem Mac. Mehrere Fenster lassen sich zu Tabs zusammenfassen.
@MainActor
final class BrowserWindowController: NSWindowController, NSWindowDelegate {
    var onClose: (() -> Void)?
    private let model: BrowserModel

    init(model: BrowserModel) {
        self.model = model
        let host = NSHostingController(rootView: BrowserView(model: model, close: {}))
        host.sceneBridgingOptions = [.title, .toolbars]
        let window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.toolbarStyle = .unified
        window.tabbingMode = .preferred
        window.tabbingIdentifier = "SchulAppBrowser"
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 1100, height: 780))
        window.center()
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) wird nicht unterstützt") }

    func windowWillClose(_ notification: Notification) {
        model.webView.stopLoading()
        onClose?()
    }
}
#endif
