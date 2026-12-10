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
        ZStack {
            VStack(spacing: 0) {
                macBar
                Divider()
                WebViewContainer(webView: model.webView)
                    .overlay(alignment: .top) { progressBar }
            }
            .opacity(model.child == nil ? 1 : 0)
            .disabled(model.child != nil)
            if let child = model.child {
                BrowserView(model: child) { model.child = nil }
                    .background(Color(nsColor: .windowBackgroundColor))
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

    #if os(macOS)
    /// Leiste über der Seite (Mac): Fertig, Vor/Zurück, Titel, Neu laden, Safari.
    private var macBar: some View {
        HStack(spacing: 12) {
            Button("Fertig", action: close)
                .keyboardShortcut(.cancelAction)
            backButton.labelStyle(.iconOnly)
            forwardButton.labelStyle(.iconOnly)
            Text(model.displayTitle)
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity)
            reloadButton.labelStyle(.iconOnly)
            safariButton.labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
    #endif
}
