import Foundation
import WebKit
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Steuert die WebView mit der eingebauten Lehrer-App.
@MainActor
final class MainWebController: NSObject, WKNavigationDelegate, WKUIDelegate {
    let webView: WKWebView
    private let downloads = DownloadHandler()

    override init() {
        webView = WKWebView(frame: .zero, configuration: WebConfig.main())
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        downloads.webView = webView
        #if os(iOS)
        // Die Web-App berücksichtigt die Ränder (Notch, Home-Balken) selbst über env(safe-area-inset-*).
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        #else
        webView.allowsMagnification = true
        #endif
        #if DEBUG
        webView.isInspectable = true
        #endif
        webView.load(URLRequest(url: AppConfig.startURL))
    }

    func reload() {
        webView.reload()
    }

    // MARK: Navigation

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        // Eingebettete Rahmen (iframes) normal laden.
        if let frame = navigationAction.targetFrame, !frame.isMainFrame {
            decisionHandler(.allow)
            return
        }
        switch LinkPolicy.route(url) {
        case .app, .inline:
            decisionHandler(.allow)
        case .inApp(let target):
            AppModel.shared.openInApp(target)
            decisionHandler(.cancel)
        case .safari(let target):
            Platform.openInSafari(target)
            decisionHandler(.cancel)
        case .system(let target):
            Platform.openExternally(target)
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = downloads
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = downloads
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Direktlinks für die Leiste übernehmen (kurz warten, bis die Lehrer-App gestartet ist).
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            AppModel.shared.refreshQuickLinks()
            AppModel.shared.syncNav()
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    // MARK: Neue Fenster (target="_blank", window.open)

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        switch LinkPolicy.route(url) {
        case .app:
            return nil
        case .safari(let target):
            Platform.openInSafari(target)
            return nil
        case .system(let target):
            Platform.openExternally(target)
            return nil
        case .inApp, .inline:
            let browser = BrowserModel(webView: WKWebView(frame: .zero, configuration: configuration))
            AppModel.shared.present(browser)
            return browser.webView
        }
    }

    // MARK: Dialoge

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        WebDialogs.alert(message, in: webView, done: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        WebDialogs.confirm(message, in: webView, done: completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        WebDialogs.prompt(prompt, defaultText: defaultText, in: webView, done: completionHandler)
    }

    #if os(macOS)
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        WebDialogs.openPanel(parameters, in: webView, done: completionHandler)
    }
    #endif
}
