import SwiftUI
import WebKit

/// Bettet eine vorhandene WKWebView in SwiftUI ein. Die WebView selbst gehört dem Modell,
/// damit sie beim Neuzeichnen der Oberfläche nicht neu geladen wird.
#if os(iOS)
struct WebViewContainer: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#else
struct WebViewContainer: NSViewRepresentable {
    let webView: WKWebView
    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#endif
