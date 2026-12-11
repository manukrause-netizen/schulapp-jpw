import Foundation
import WebKit

/// Hält Anmeldungen über das Beenden der App hinaus.
/// Schulmanager, ByCS und Outlook melden über Sitzungs-Cookies an, die WKWebView beim Beenden verwirft.
/// Für die Schul-Dienste werden sie deshalb in dauerhafte Cookies (7 Tage) umgewandelt.
/// Läuft die Anmeldung auf dem Server ab, füllt LoginAutofill die Anmeldedaten wieder aus.
@MainActor
enum SessionKeeper {
    static let domains = ["bycs.de", "schulmanager-online.de", "schule.bayern.de", "ais-chat.schule"]
    static let lifetime: TimeInterval = 7 * 24 * 3600

    static func persist() {
        let store = WKWebsiteDataStore.default().httpCookieStore
        store.getAllCookies { cookies in
            for cookie in cookies where cookie.isSessionOnly && isSchoolDomain(cookie.domain) {
                var properties = cookie.properties ?? [:]
                properties[.expires] = Date().addingTimeInterval(lifetime)
                properties.removeValue(forKey: .discard)
                properties.removeValue(forKey: .maximumAge)
                if let lasting = HTTPCookie(properties: properties) {
                    store.setCookie(lasting)
                }
            }
        }
    }

    private static func isSchoolDomain(_ domain: String) -> Bool {
        let d = domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return domains.contains { d == $0 || d.hasSuffix("." + $0) }
    }
}
