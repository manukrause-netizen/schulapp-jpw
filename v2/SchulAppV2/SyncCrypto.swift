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
            case .notASyncFile: return "Das ist keine SchulApp-Sync-Datei."
            case .unsupportedVersion: return "Die Sync-Datei stammt aus einer neueren App-Version."
            case .wrongPassword: return "Sync-Passwort falsch oder Datei beschädigt."
            case .keyDerivation: return "Schlüssel konnte nicht erzeugt werden."
            }
        }
    }

    static func deriveKey(password: String, salt: Data, rounds: UInt32) throws -> SymmetricKey {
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

    static func encrypt(_ plain: Data, password: String, rounds: UInt32 = defaultRounds) throws -> Data {
        var salt = Data(count: 16)
        _ = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        let key = try deriveKey(password: password, salt: salt, rounds: rounds)
        let box = try AES.GCM.seal(plain, using: key, authenticating: magic)
        var out = magic
        out.append(version)
        withUnsafeBytes(of: rounds.bigEndian) { out.append(contentsOf: $0) }
        out.append(salt)
        out.append(box.combined!)
        return out
    }

    static func decrypt(_ file: Data, password: String) throws -> Data {
        let d = Data(file)
        guard d.count > 4 + 1 + 4 + 16 + 28, d.prefix(4) == magic else { throw Failure.notASyncFile }
        guard d[d.startIndex + 4] == version else { throw Failure.unsupportedVersion }
        let r = d.subdata(in: d.startIndex + 5 ..< d.startIndex + 9)
        let rounds = r.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        let salt = d.subdata(in: d.startIndex + 9 ..< d.startIndex + 25)
        let sealed = d.subdata(in: d.startIndex + 25 ..< d.endIndex)
        let key = try deriveKey(password: password, salt: salt, rounds: rounds)
        do {
            return try AES.GCM.open(try AES.GCM.SealedBox(combined: sealed), using: key, authenticating: magic)
        } catch {
            throw Failure.wrongPassword
        }
    }
}
