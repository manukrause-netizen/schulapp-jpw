import Foundation
import Security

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

    @discardableResult
    static func set(_ value: String, for account: String) -> Bool {
        SecItemDelete(basis(account) as CFDictionary)
        guard !value.isEmpty else { return true }
        var add = basis(account)
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let st = SecItemAdd(add as CFDictionary, nil)
        #if os(macOS)
        if st == errSecMissingEntitlement {
            // Unsignierter Build: dann bleibt nur der alte Schlüsselbund.
            var alt = basis(account, modern: false)
            SecItemDelete(alt as CFDictionary)
            alt[kSecValueData as String] = Data(value.utf8)
            SecItemAdd(alt as CFDictionary, nil)
            return false
        }
        #endif
        return st == errSecSuccess
    }

    static func get(_ account: String) -> String {
        if let v = lesen(basis(account)) { return v }
        #if os(macOS)
        // Einmalig aus dem alten Anmelde-Schlüsselbund übernehmen (frühere Testversionen).
        if let alt = lesen(basis(account, modern: false)) {
            if set(alt, for: account) { SecItemDelete(basis(account, modern: false) as CFDictionary) }
            return alt
        }
        #endif
        return ""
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
        SecItemDelete(basis(account) as CFDictionary)
        SecItemDelete(basis(account, modern: false) as CFDictionary)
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
