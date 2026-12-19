import Foundation

/// Zugriff auf ByCS-Drive (ownCloud Infinite Scale) mit dem Anmeldetoken der Drive-Seite in der App.
struct DriveSpace: Identifiable, Hashable {
    let id: String
    let name: String
    let dav: String

    /// Schüler-Spaces heißen „Klasse – Name“ (wie im Austeiltool aus Version 1).
    static let trenner = " – "
    var klasse: String? { name.contains(Self.trenner) ? name.components(separatedBy: Self.trenner).first : nil }
    var schueler: String {
        guard let r = name.range(of: Self.trenner) else { return name }
        return String(name[r.upperBound...])
    }
}

struct DriveEintrag: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let ordner: Bool
    let etag: String?
    let geaendert: Date?
}

enum DriveFehler: LocalizedError {
    case nichtAngemeldet
    case http(Int, String)
    var errorDescription: String? {
        switch self {
        case .nichtAngemeldet: return "Nicht bei ByCS-Drive angemeldet. Öffne das Modul ByCS-Drive und melde dich an."
        case let .http(code, text): return "ByCS-Drive meldet Fehler \(code)" + (text.isEmpty ? "" : ": \(text)")
        }
    }
}

@MainActor
enum DriveAPI {
    static let basis = "https://7743.drive.bycs.de"

    @discardableResult
    static func anfrage(_ url: URL, methode: String = "GET", header: [String: String] = [:], body: Data? = nil,
                        erlaubt: [Int] = []) async throws -> (Data, HTTPURLResponse) {
        guard let token = await DriveBrowser.shared.token() else { throw DriveFehler.nichtAngemeldet }
        var r = URLRequest(url: url)
        r.httpMethod = methode
        r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        for (k, v) in header { r.setValue(v, forHTTPHeaderField: k) }
        r.httpBody = body
        r.cachePolicy = .reloadIgnoringLocalCacheData
        let (d, antwort) = try await URLSession.shared.data(for: r)
        guard let h = antwort as? HTTPURLResponse else { throw DriveFehler.http(0, "") }
        if h.statusCode == 401 { throw DriveFehler.nichtAngemeldet }
        guard (200..<300).contains(h.statusCode) || erlaubt.contains(h.statusCode) else {
            throw DriveFehler.http(h.statusCode, String(data: d.prefix(160), encoding: .utf8) ?? "")
        }
        return (d, h)
    }

    /// Alle Projekt-Spaces (darunter die Schüler-Spaces).
    static func spaces() async throws -> [DriveSpace] {
        let (d, _) = try await anfrage(URL(string: basis + "/graph/v1.0/me/drives")!)
        let json = try JSONSerialization.jsonObject(with: d) as? [String: Any]
        let werte = json?["value"] as? [[String: Any]] ?? []
        return werte.compactMap { w in
            guard w["driveType"] as? String == "project",
                  let id = w["id"] as? String, let name = w["name"] as? String,
                  let root = w["root"] as? [String: Any], root["deleted"] == nil,
                  var dav = root["webDavUrl"] as? String else { return nil }
            while dav.hasSuffix("/") { dav.removeLast() }
            return DriveSpace(id: id, name: name, dav: dav)
        }
    }

    static func url(_ s: DriveSpace, _ pfad: String) -> URL {
        var erlaubt = CharacterSet.urlPathAllowed
        erlaubt.remove(charactersIn: "/")
        let teile = pfad.split(separator: "/").map { String($0).addingPercentEncoding(withAllowedCharacters: erlaubt) ?? String($0) }
        return URL(string: s.dav + (teile.isEmpty ? "" : "/" + teile.joined(separator: "/")))!
    }

    /// Inhalt eines Ordners; nil, wenn es ihn nicht gibt.
    static func liste(_ s: DriveSpace, _ pfad: String) async throws -> [DriveEintrag]? {
        let (d, h) = try await anfrage(url(s, pfad), methode: "PROPFIND", header: ["Depth": "1"], erlaubt: [404])
        if h.statusCode == 404 { return nil }
        let p = PropfindParser()
        let x = XMLParser(data: d)
        x.shouldProcessNamespaces = true
        x.delegate = p
        x.parse()
        return p.eintraege.dropFirst().filter { !$0.name.isEmpty && !$0.name.hasPrefix(".") }
    }

    static func laden(_ s: DriveSpace, _ pfad: String) async throws -> Data {
        try await anfrage(url(s, pfad)).0
    }

    /// Datei schreiben (überschreibt); gibt das neue ETag zurück.
    static func speichern(_ s: DriveSpace, _ pfad: String, _ daten: Data, typ: String) async throws -> String? {
        let (_, h) = try await anfrage(url(s, pfad), methode: "PUT", header: ["Content-Type": typ], body: daten)
        return (h.value(forHTTPHeaderField: "OC-ETag") ?? h.value(forHTTPHeaderField: "ETag"))?
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"W/"))
    }
}

/// Liest die WebDAV-Antwort auf PROPFIND.
final class PropfindParser: NSObject, XMLParserDelegate {
    var eintraege: [DriveEintrag] = []
    private var href = "", etag: String?, mod: Date?, ordner = false
    private var text = ""
    private static let df: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return f
    }()

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String] = [:]) {
        text = ""
        if name == "response" { href = ""; etag = nil; mod = nil; ordner = false }
        if name == "collection" { ordner = true }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch name {
        case "href": href = t
        case "getetag": etag = t.trimmingCharacters(in: CharacterSet(charactersIn: "\"W/"))
        case "getlastmodified": mod = Self.df.date(from: t)
        case "response":
            var h = href
            while h.hasSuffix("/") { h.removeLast() }
            let n = (h.split(separator: "/").last.map(String.init) ?? "").removingPercentEncoding ?? ""
            eintraege.append(DriveEintrag(name: n, ordner: ordner, etag: etag, geaendert: mod))
        default: break
        }
        text = ""
    }
}

/// Person oder Gruppe aus der Benutzersuche von ByCS-Drive.
struct DrivePerson: Identifiable, Hashable {
    let id: String
    let name: String
    let gruppe: Bool
}

// MARK: - Austeilen: Ordner, eigener Drive, Schüler-Spaces anlegen

extension DriveAPI {
    /// Graph-Aufruf mit JSON-Antwort.
    static func json(_ pfad: String, methode: String = "GET", body: [String: Any]? = nil,
                     erlaubt: [Int] = []) async throws -> ([String: Any], Int) {
        let daten = try body.map { try JSONSerialization.data(withJSONObject: $0) }
        let (d, h) = try await anfrage(URL(string: basis + pfad)!, methode: methode,
                                       header: body == nil ? [:] : ["Content-Type": "application/json"],
                                       body: daten, erlaubt: erlaubt)
        let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] ?? [:]
        return (j, h.statusCode)
    }

    /// Der persönliche Bereich „Mein ByCS-Drive“.
    static func persoenlich() async throws -> DriveSpace {
        let (j, _) = try await json("/graph/v1.0/me/drives")
        for w in j["value"] as? [[String: Any]] ?? [] {
            guard w["driveType"] as? String == "personal", let id = w["id"] as? String,
                  let root = w["root"] as? [String: Any], var dav = root["webDavUrl"] as? String else { continue }
            while dav.hasSuffix("/") { dav.removeLast() }
            return DriveSpace(id: id, name: "Mein ByCS-Drive", dav: dav)
        }
        throw DriveFehler.http(404, "Persönlicher Drive nicht gefunden.")
    }

    /// Legt alle fehlenden Ordner eines Pfads an; gibt die Zahl der neuen Ordner zurück.
    @discardableResult
    static func ordnerAnlegen(_ s: DriveSpace, _ pfad: String) async throws -> Int {
        var neu = 0, bisher: [String] = []
        for teil in pfad.split(separator: "/") {
            bisher.append(String(teil))
            let (_, h) = try await anfrage(url(s, bisher.joined(separator: "/")), methode: "MKCOL", erlaubt: [405])
            if h.statusCode != 405 { neu += 1 }
        }
        return neu
    }

    /// Datei oder Ordner (mit Inhalt) löschen; false, wenn es ihn nicht gab.
    @discardableResult
    static func loeschen(_ s: DriveSpace, _ pfad: String) async throws -> Bool {
        guard !pfad.isEmpty else { return false } // nie den ganzen Space
        let (_, h) = try await anfrage(url(s, pfad), methode: "DELETE", erlaubt: [404])
        return h.statusCode != 404
    }

    private static func q(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? text
    }

    /// Sucht Personen und Gruppen (z. B. Klassengruppen) im ByCS-Verzeichnis.
    static func suche(_ text: String) async throws -> [DrivePerson] {
        let s = q("\"\(text)\"")
        async let n = json("/graph/v1.0/users?$search=\(s)")
        async let g = json("/graph/v1.0/groups?$search=\(s)")
        func liste(_ j: [String: Any], gruppe: Bool) -> [DrivePerson] {
            (j["value"] as? [[String: Any]] ?? []).compactMap { w in
                guard let id = w["id"] as? String else { return nil }
                return DrivePerson(id: id, name: w["displayName"] as? String ?? id, gruppe: gruppe)
            }
        }
        let (gruppen, _) = try await g
        let (nutzer, _) = try await n
        return Array((liste(gruppen, gruppe: true) + liste(nutzer, gruppe: false)).prefix(30))
    }

    static func mitglieder(gruppe id: String) async throws -> [DrivePerson] {
        let (j, _) = try await json("/graph/v1.0/groups/\(id)?$expand=members")
        return (j["members"] as? [[String: Any]] ?? []).compactMap { w in
            guard let id = w["id"] as? String else { return nil }
            return DrivePerson(id: id, name: w["displayName"] as? String ?? id, gruppe: false)
        }
    }

    /// Neuer Projekt-Space; gibt seine ID zurück.
    static func spaceAnlegen(_ name: String) async throws -> String {
        let (j, _) = try await json("/graph/v1.0/drives", methode: "POST", body: ["name": name, "driveType": "project"])
        guard let id = j["id"] as? String else { throw DriveFehler.http(0, "Space wurde nicht angelegt.") }
        return id
    }

    /// Rollen-IDs „Kann bearbeiten“ von oCIS.
    private static let bearbeitenRollen = ["3284f2d5-0070-4ad8-ac40-c247f7c1fb27", "58c63c02-1d89-4572-916a-870abc5a1b7d"]

    /// Gibt dem Schüler Bearbeitungsrechte in seinem Space (wie im Austeiltool aus Version 1).
    static func freigeben(drive: String, nutzer: String) async throws {
        func rechte() async -> [String: Any] {
            (try? await json("/graph/v1beta1/drives/\(drive)/root/permissions").0) ?? [:]
        }
        func hat(_ j: [String: Any]) -> Bool {
            (j["value"] as? [[String: Any]] ?? []).contains { p in
                ((p["grantedToV2"] as? [String: Any])?["user"] as? [String: Any])?["id"] as? String == nutzer
            }
        }
        let jetzt = await rechte()
        if hat(jetzt) { return }
        let erlaubt = jetzt["@libre.graph.permissions.roles.allowedValues"] as? [[String: Any]] ?? []
        let ids = erlaubt.compactMap { $0["id"] as? String }
        var kandidaten = bearbeitenRollen.filter { ids.contains($0) }
        for r in erlaubt {
            let name = r["displayName"] as? String ?? "", text = name + (r["description"] as? String ?? "")
            if text.range(of: "edit|bearbeit", options: [.regularExpression, .caseInsensitive]) != nil,
               name.range(of: "manag|verwalt", options: [.regularExpression, .caseInsensitive]) == nil,
               let id = r["id"] as? String { kandidaten.append(id) }
        }
        if erlaubt.isEmpty { kandidaten += bearbeitenRollen }
        var grund = "keine passende Rolle"
        var gesehen = Set<String>()
        for rolle in kandidaten where gesehen.insert(rolle).inserted {
            let body: [String: Any] = ["recipients": [["objectId": nutzer, "@libre.graph.recipient.type": "user"]],
                                       "roles": [rolle]]
            let (j, code) = try await json("/graph/v1beta1/drives/\(drive)/root/invite", methode: "POST", body: body,
                                           erlaubt: [400, 403, 409])
            if (200..<300).contains(code) || code == 409 { return }
            if hat(await rechte()) { return }
            grund = "\(code) " + (((j["error"] as? [String: Any])?["message"] as? String) ?? "")
        }
        throw DriveFehler.http(0, "Berechtigung abgelehnt: " + grund)
    }
}
