import Foundation

/// Entscheidet, wo ein Link geöffnet wird.
/// - Lehrer-App selbst: bleibt in der App.
/// - Alle Internetseiten (Schulmanager, Mail, Moodle, ByCS-Drive …): als Tab in der App.
///   Das Austeiltool ist im ByCS-Drive-Tab eingebaut, Safari wird dafür nicht mehr gebraucht.
/// - „x-safari-https://…“: Safari (nur, wenn die Web-App das ausdrücklich verlangt).
/// - mailto:, tel: usw.: die zuständige App des Systems.
enum LinkPolicy {
    enum Route {
        case app
        case inline
        case inApp(URL)
        case safari(URL)
        case system(URL)
    }

    /// Eingebaute Seiten (schulapp://app/pdf.html) auf ihre Online-Adresse abbilden, sonst unverändert.
    static func onlineURL(_ url: URL) -> URL {
        if case .inApp(let online) = route(url) { return online }
        return url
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
            return .inApp(url)
        default:
            // Die Web-App nutzt auf dem iPad „x-safari-https://…“, um Safari zu öffnen.
            if scheme.hasPrefix("x-safari-"),
               let inner = URL(string: String(url.absoluteString.dropFirst("x-safari-".count))) {
                return .safari(inner)
            }
            return .system(url)
        }
    }
}
