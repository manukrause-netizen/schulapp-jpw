import Foundation

/// Einstellungen der App. Jamf kann `ServerURL` und `WebBase` per App-Konfiguration vorgeben,
/// sonst gelten die Standardwerte unten.
enum AppConfig {
    /// Eigenes Schema, unter dem die eingebaute Web-App läuft. Bleibt immer gleich,
    /// damit die gespeicherten Daten (localStorage) bei App-Updates erhalten bleiben.
    static let scheme = "schulapp"
    static let host = "app"
    static let startURL = URL(string: "\(scheme)://\(host)/index.html")!

    /// Online-Adresse der Web-App. Seiten, die nicht eingebaut sind (z. B. pdf.html),
    /// werden von hier geladen. Nach dem Umzug auf den Gemeindeserver hier oder in Jamf ändern.
    static let defaultWebBase = "https://manukrause-netizen.github.io/schulapp-jpw/"

    /// Adresse von sync.php auf dem Schulserver. Leer, solange es noch keinen Schulserver gibt –
    /// dann verhält sich die App wie die Version auf GitHub.
    static let defaultServerURL = ""

    static var webBase: URL {
        var s = setting("WebBase") ?? defaultWebBase
        if !s.hasSuffix("/") { s += "/" }
        return URL(string: s) ?? URL(string: defaultWebBase)!
    }

    static var serverURL: String { setting("ServerURL") ?? defaultServerURL }

    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    #if os(iOS)
    static let platform = "ios"
    #else
    static let platform = "macos"
    #endif

    /// Liest eine verwaltete Einstellung: iPad über die Jamf-App-Konfiguration,
    /// Mac über ein Konfigurationsprofil (verwaltete Einstellungen der App).
    private static func setting(_ key: String) -> String? {
        let managed = UserDefaults.standard.dictionary(forKey: "com.apple.configuration.managed")
        let value = (managed?[key] as? String) ?? UserDefaults.standard.string(forKey: key)
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}
