import Foundation
import Security

/// Speichert Anmeldedaten im Schlüsselbund des Geräts (verschlüsselt, nur für diese App).
/// Je Anmeldeseite (Host) genau ein Eintrag. Nichts verlässt das Gerät.
enum CredentialStore {
    struct Credential { let user: String; let password: String }

    private static let neverKey = "LoginAutofill.never"

    static func load(host: String) -> Credential? {
        var query = baseQuery(host)
        query[kSecReturnAttributes as String] = true
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let item = result as? [String: Any],
              let data = item[kSecValueData as String] as? Data,
              let password = String(data: data, encoding: .utf8) else { return nil }
        let user = item[kSecAttrAccount as String] as? String ?? ""
        return Credential(user: user, password: password)
    }

    static func save(_ credential: Credential, host: String) {
        SecItemDelete(baseQuery(host) as CFDictionary)
        var item = baseQuery(host)
        item[kSecAttrAccount as String] = credential.user
        item[kSecValueData as String] = Data(credential.password.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        item[kSecAttrLabel as String] = "SchulApp JPW – \(host)"
        SecItemAdd(item as CFDictionary, nil)
    }

    /// Löscht alle gespeicherten Anmeldedaten und die „Nie“-Liste.
    static func deleteAll() {
        let query: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                    kSecAttrDescription as String: "SchulApp JPW"]
        // macOS löscht je Aufruf ggf. nur einen Eintrag – so lange wiederholen, bis nichts mehr da ist.
        for _ in 0..<100 where SecItemDelete(query as CFDictionary) == errSecSuccess {}
        UserDefaults.standard.removeObject(forKey: neverKey)
    }

    static func isNever(_ host: String) -> Bool {
        (UserDefaults.standard.stringArray(forKey: neverKey) ?? []).contains(host)
    }

    static func setNever(_ host: String) {
        var list = UserDefaults.standard.stringArray(forKey: neverKey) ?? []
        if !list.contains(host) { list.append(host) }
        UserDefaults.standard.set(list, forKey: neverKey)
    }

    private static func baseQuery(_ host: String) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                kSecAttrServer as String: host,
                                kSecAttrProtocol as String: kSecAttrProtocolHTTPS,
                                kSecAttrDescription as String: "SchulApp JPW"]
        #if os(macOS)
        // Moderner Schlüsselbund (keine Rückfragen nach jedem Build). Braucht ein gesetztes Team;
        // ohne Team weicht die App automatisch auf den klassischen Schlüsselbund aus.
        if useDataProtection { q[kSecUseDataProtectionKeychain as String] = true }
        #endif
        return q
    }

    #if os(macOS)
    /// Wird false, sobald der moderne Schlüsselbund fehlt (App ohne Team signiert).
    private static let useDataProtection: Bool = {
        let probe: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                    kSecAttrServer as String: "probe.schulapp.invalid",
                                    kSecUseDataProtectionKeychain as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        return SecItemCopyMatching(probe as CFDictionary, nil) != errSecMissingEntitlement
    }()
    #endif
}
