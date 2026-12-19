import Foundation
import CryptoKit
import CommonCrypto

/// Verschlüsselung der Sync-Datei: AES-256-GCM, Schlüssel per PBKDF2-SHA256 aus dem Sync-Passwort.
/// Dateiformat: "SAJ2" | Version (1 Byte) | Runden (UInt32 BE) | Salz (16 Byte) | Nonce+Chiffrat+Tag
enum SyncCrypto {
    static let magic = Data("SAJ2".utf8)
    static let version: UInt8 = 1
    static let defaultRounds: UInt32 = 600_000

    enum Failure: LocalizedError {
        case notASyncFile, unsupportedVersion, wrongPassword, keyDerivation
        var errorDescription: String? {
            switch self {
            case .notASyncFile: return "Das ist keine Sync-Datei von Lehrerpult."
            case .unsupportedVersion: return "Die Sync-Datei stammt aus einer neueren App-Version. Bitte die App aktualisieren."
            case .wrongPassword: return "Sync-Passwort falsch oder Datei beschädigt. Wurde das Sync-Passwort auf einem anderen Gerät geändert? Dann unter Einstellungen → ByCS-Drive & Abgleich → „Anderen Ordner oder anderes Sync-Passwort wählen …“ das neue eingeben."
            case .keyDerivation: return "Schlüssel konnte nicht erzeugt werden."
            }
        }
    }

    /// Ein abgeleiteter Schlüssel mit seinem Salz. Das Ableiten dauert bewusst lange,
    /// deshalb merkt sich die App den Schlüssel, solange sie läuft.
    struct Key {
        let salt: Data
        let rounds: UInt32
        let key: SymmetricKey
    }

    static func newKey(password: String, rounds: UInt32 = defaultRounds) throws -> Key {
        var salt = Data(count: 16)
        let st = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        guard st == errSecSuccess else { throw Failure.keyDerivation }
        return Key(salt: salt, rounds: rounds, key: try derive(password: password, salt: salt, rounds: rounds))
    }

    static func derive(password: String, salt: Data, rounds: UInt32) throws -> SymmetricKey {
        var key = Data(count: 32)
        let pw = Array(password.utf8)
        let status = key.withUnsafeMutableBytes { keyPtr in
            salt.withUnsafeBytes { saltPtr in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
                                     pw.map { Int8(bitPattern: $0) }, pw.count,
                                     saltPtr.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds,
                                     keyPtr.bindMemory(to: UInt8.self).baseAddress, 32)
            }
        }
        guard status == kCCSuccess else { throw Failure.keyDerivation }
        return SymmetricKey(data: key)
    }

    static func encrypt(_ plain: Data, with k: Key) throws -> Data {
        let box = try AES.GCM.seal(plain, using: k.key, authenticating: magic)
        var out = magic
        out.append(version)
        withUnsafeBytes(of: k.rounds.bigEndian) { out.append(contentsOf: $0) }
        out.append(k.salt)
        out.append(box.combined!)
        return out
    }

    /// Liest Salz und Runden aus dem Dateikopf.
    static func header(_ file: Data) throws -> (salt: Data, rounds: UInt32, sealed: Data) {
        let d = Data(file)
        guard d.count > 4 + 1 + 4 + 16 + 28, d.prefix(4) == magic else { throw Failure.notASyncFile }
        guard d[d.startIndex + 4] == version else { throw Failure.unsupportedVersion }
        let r = d.subdata(in: d.startIndex + 5 ..< d.startIndex + 9)
        let rounds = r.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        let salt = d.subdata(in: d.startIndex + 9 ..< d.startIndex + 25)
        return (salt, rounds, d.subdata(in: d.startIndex + 25 ..< d.endIndex))
    }

    static func decrypt(_ file: Data, password: String, known: Key?) throws -> (plain: Data, key: Key) {
        let h = try header(file)
        let k: Key
        if let known, known.salt == h.salt, known.rounds == h.rounds {
            k = known
        } else {
            k = Key(salt: h.salt, rounds: h.rounds, key: try derive(password: password, salt: h.salt, rounds: h.rounds))
        }
        do {
            let plain = try AES.GCM.open(try AES.GCM.SealedBox(combined: h.sealed), using: k.key, authenticating: magic)
            return (plain, k)
        } catch {
            throw Failure.wrongPassword
        }
    }
}
