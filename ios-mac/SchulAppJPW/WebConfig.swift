import WebKit
#if os(iOS)
import UIKit
#endif

/// Gemeinsame Einstellungen für alle WebViews der App.
@MainActor
enum WebConfig {
    /// Ergänzt die Browserkennung um „Safari“, damit Schulmanager, Outlook im Web usw.
    /// die App wie Safari behandeln.
    static var applicationName: String {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .phone {
            return "Version/18.0 Mobile/15E148 Safari/604.1"
        }
        #endif
        return "Version/18.0 Safari/605.1.15"
    }

    /// Grundeinstellungen: dauerhafter Datenspeicher (Anmeldungen und localStorage bleiben erhalten).
    static func base() -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = applicationName
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        // Anmeldedaten merken und ausfüllen (eigene Skript-Welt, die Webseite sieht die Daten nicht).
        config.userContentController.addScriptMessageHandler(
            LoginAutofill.shared, contentWorld: LoginAutofill.world, name: LoginAutofill.handlerName)
        config.userContentController.addUserScript(
            WKUserScript(source: LoginAutofill.script, injectionTime: .atDocumentEnd,
                         forMainFrameOnly: false, in: LoginAutofill.world))
        // Zähler für ungelesene Nachrichten (Outlook im Web).
        config.userContentController.add(UnreadWatcher.shared, name: UnreadWatcher.handlerName)
        config.userContentController.addUserScript(
            WKUserScript(source: UnreadWatcher.script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        #if os(iOS)
        config.allowsInlineMediaPlayback = true
        config.dataDetectorTypes = []
        #endif
        return config
    }

    /// Einstellungen für die eingebaute Lehrer-App.
    static func main() -> WKWebViewConfiguration {
        let config = base()
        config.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: AppConfig.scheme)
        let script = WKUserScript(source: nativeInfoScript(), injectionTime: .atDocumentStart, forMainFrameOnly: true)
        config.userContentController.addUserScript(script)
        // Design „Module“: Direktlinks in der Seitenleiste der Lehrer-App.
        let nav = "window.SCHULAPP_NAV={modules:\(AppDesign.current == .modules),active:null,badge:{}};"
        config.userContentController.addUserScript(
            WKUserScript(source: nav, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.add(NavBridge.shared, name: NavBridge.handlerName)
        return config
    }

    /// Teilt der Web-App mit, dass sie in der nativen App läuft (window.SCHULAPP_NATIVE).
    private static func nativeInfoScript() -> String {
        let info: [String: String] = [
            "platform": AppConfig.platform,
            "version": AppConfig.version,
            "server": AppConfig.serverURL,
            "webBase": AppConfig.webBase.absoluteString
        ]
        let data = (try? JSONSerialization.data(withJSONObject: info)) ?? Data("{}".utf8)
        let json = String(data: data, encoding: .utf8) ?? "{}"
        // Lehrer-App in der nativen App immer hell (data-theme="light" schaltet den dunklen Modus ab).
        return "window.SCHULAPP_NATIVE=Object.freeze(\(json));document.documentElement.setAttribute('data-theme','light');"
    }

    /// Einfache Fehlerseite für den In-App-Browser.
    static func errorPage(_ message: String) -> String {
        let safe = message
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
        return """
        <!DOCTYPE html><html lang="de"><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>body{font:17px -apple-system,system-ui,sans-serif;color:#333;background:#f5f5f7;margin:0;
        display:flex;align-items:center;justify-content:center;min-height:100vh;text-align:center}
        div{max-width:420px;padding:24px}h1{font-size:22px}p{color:#666}
        @media(prefers-color-scheme:dark){body{background:#1c1c1e;color:#eee}p{color:#aaa}}</style></head>
        <body><div><h1>Seite konnte nicht geladen werden</h1><p>\(safe)</p>
        <p>Bitte die Internetverbindung prüfen und neu laden.</p></div></body></html>
        """
    }
}
