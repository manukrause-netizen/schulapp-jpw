import Foundation
import Security
import os

/// Zugangsdaten im Schlüsselbund (nur dieses Gerät, nicht über iCloud, nur lesbar solange das Gerät entsperrt ist).
/// Auf dem Mac wird der moderne Schlüsselbund wie auf dem iPad verwendet; der alte
/// Anmelde-Schlüsselbund fragt sonst bei jedem neuen Build nach dem Mac-Passwort.
enum Keychain {
    private static let service = "de.jpwtheres.schulapp.v2"

    private static func basis(_ account: String, modern: Bool = true) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: service,
                                kSecAttrAccount as String: account]
        #if os(macOS)
        if modern { q[kSecUseDataProtectionKeychain as String] = true }
        #endif
        return q
    }

    /// Speichert den Wert und prüft ihn durch Zurücklesen. false = nicht gespeichert.
    @discardableResult
    static func set(_ value: String, for account: String) -> Bool {
        guard !value.isEmpty else { entfernen(account); return true }
        let st = schreiben(value, account, modern: true)
        #if os(macOS)
        if st == errSecSuccess {
            loeschen(account, modern: false)   // sonst bliebe ein veralteter Eintrag liegen
        } else {
            // Ohne Schlüsselbund-Berechtigung (errSecMissingEntitlement) bleibt am Mac nur der alte Schlüsselbund.
            let alt = schreiben(value, account, modern: false)
            if alt != errSecSuccess { melden("Speichern", alt) }
        }
        #else
        if st != errSecSuccess { melden("Speichern", st) }
        #endif
        return get(account) == value
    }

    static func get(_ account: String) -> String {
        if let v = lesen(basis(account)) { return v }
        #if os(macOS)
        // Aus dem alten Anmelde-Schlüsselbund übernehmen, wenn der moderne verfügbar ist.
        if let alt = lesen(basis(account, modern: false)) {
            if !alt.isEmpty, schreiben(alt, account, modern: true) == errSecSuccess { loeschen(account, modern: false) }
            return alt
        }
        #endif
        return ""
    }

    /// Erst aktualisieren, nur sonst neu anlegen. Löschen und neu anlegen geht im alten Schlüsselbund nicht, wenn
    /// ein anders signierter Build den Eintrag angelegt hat: Löschen scheitert (errSecInvalidOwnerEdit), Anlegen
    /// dann auch (errSecDuplicateItem), und das alte Passwort bliebe unbemerkt stehen.
    private static func schreiben(_ value: String, _ account: String, modern: Bool) -> OSStatus {
        var werte: [String: Any] = [kSecValueData as String: Data(value.utf8)]
        if modern { werte[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly }
        let q = basis(account, modern: modern)
        let st = SecItemUpdate(q as CFDictionary, werte as CFDictionary)
        guard st == errSecItemNotFound else { return st }
        return SecItemAdd(q.merging(werte) { $1 } as CFDictionary, nil)
    }

    /// Löscht einen Eintrag. Lässt er sich nicht löschen (anders signierter Build), wird wenigstens sein Inhalt geleert.
    private static func loeschen(_ account: String, modern: Bool) {
        let q = basis(account, modern: modern)
        let st = SecItemDelete(q as CFDictionary)
        guard st != errSecSuccess, st != errSecItemNotFound, st != errSecMissingEntitlement else { return }
        let leer = SecItemUpdate(q as CFDictionary, [kSecValueData as String: Data()] as CFDictionary)
        if leer != errSecSuccess { melden("Löschen", leer) }
    }

    /// Nur der Fehlercode, nie Inhalte.
    private static func melden(_ was: String, _ st: OSStatus) {
        Logger(subsystem: service, category: "Schluesselbund").error("\(was, privacy: .public) fehlgeschlagen: \(st, privacy: .public)")
    }

    /// Hebt ältere Einträge („nach erster Entsperrung“) einmalig auf „nur wenn entsperrt“ an.
    static func schutzAnheben() {
        let merker = "v2.schluesselbundSchutz2"
        guard !UserDefaults.standard.bool(forKey: merker) else { return }
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: service]
        #if os(macOS)
        q[kSecUseDataProtectionKeychain as String] = true
        #endif
        let neu: [String: Any] = [kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let st = SecItemUpdate(q as CFDictionary, neu as CFDictionary)
        if st == errSecSuccess || st == errSecItemNotFound { UserDefaults.standard.set(true, forKey: merker) }
    }

    /// Löscht den Eintrag in beiden Schlüsselbünden.
    static func entfernen(_ account: String) {
        loeschen(account, modern: true)
        #if os(macOS)
        loeschen(account, modern: false)
        #endif
    }

    private static func lesen(_ basis: [String: Any]) -> String? {
        var q = basis
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let d = out as? Data else { return nil }
        return String(decoding: d, as: UTF8.self)
    }
}
