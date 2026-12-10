import Foundation

/// Entscheidet, wo ein Link geöffnet wird.
/// - Lehrer-App selbst: bleibt in der App.
/// - ByCS-Drive und „In PDF umwandeln“ (pdf.html): immer in Safari, damit das Austeiltool
///   (Lesezeichen in der Lesezeichenleiste) funktioniert.
/// - Alle anderen Internetseiten (Schulmanager, Mail, Moodle …): In-App-Browser.
/// - mailto:, tel: usw.: die zuständige App des Systems.
enum LinkPolicy {
    enum Route {
        case app
        case inline
        case inApp(URL)
        case safari(URL)
        case system(URL)
    }

    static func route(_ url: URL) -> Route {
        let scheme = (url.scheme ?? "").lowercased()
        switch scheme {
        case AppConfig.scheme:
            let path = url.path
            if path.isEmpty || path == "/" || path.lowercased() == "/index.html" { return .app }
            // Andere Seiten sind nicht eingebaut: online öffnen (z. B. pdf.html).
            var rel = String(path.dropFirst())
            if let q = url.query { rel += "?" + q }
            if let f = url.fragment { rel += "#" + f }
            guard let online = URL(string: rel, relativeTo: AppConfig.webBase)?.absoluteURL else { return .app }
            return route(online)
        case "about", "blob", "data", "javascript":
            return .inline
        case "http", "https":
            return opensInSafari(url) ? .safari(url) : .inApp(url)
        default:
            // Die Web-App nutzt auf dem iPad „x-safari-https://…“, um Safari zu öffnen.
            if scheme.hasPrefix("x-safari-"),
               let inner = URL(string: String(url.absoluteString.dropFirst("x-safari-".count))) {
                return .safari(inner)
            }
            return .system(url)
        }
    }

    static func opensInSafari(_ url: URL) -> Bool {
        let host = (url.host ?? "").lowercased()
        if host == "drive.bycs.de" || host.hasSuffix(".drive.bycs.de") { return true }
        return url.path.lowercased().hasSuffix("/pdf.html")
    }
}
