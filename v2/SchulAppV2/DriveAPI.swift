import Foundation

/// Zugriff auf ByCS-Drive (ownCloud Infinite Scale) mit dem Anmeldetoken der Drive-Seite in der App.
struct DriveSpace: Identifiable, Hashable {
    let id: String
    let name: String
    let dav: String

    /// Schüler-Spaces heißen „Klasse – Name“ (wie beim Austeiltool).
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
