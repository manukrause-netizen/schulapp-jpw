import Foundation

/// Lädt den Schulmanager-Kalender über den persönlichen Abo-Link (ICS) direkt in der App.
/// Anders als die Web-App braucht die native App dafür keinen Umweg über sync.php.
@MainActor
final class KalenderAbo: ObservableObject {
    struct Ereignis: Identifiable, Equatable {
        let id: String
        let titel: String
        let beginn: Date
        let ganztags: Bool
        let ort: String
        var ende: Date?
        var kategorie = ""
        var istProbe = false
        var jahrgang: Int?
        var farbe: String?
    }

    @Published private(set) var ereignisse: [Ereignis] = []
    @Published private(set) var stand: Date?
    @Published private(set) var fehler: String?
    @Published private(set) var laedt = false
    private var geladenVon: [String] = []

    /// Lädt alle aktiven Kategorien (parallel).
    func laden(_ abos: [KalenderKategorie], erzwingen: Bool = false) async {
        let urls = abos.map(\.url)
        guard !abos.isEmpty else { ereignisse = []; fehler = nil; geladenVon = []; return }
        if !erzwingen, geladenVon == urls, let stand, Date().timeIntervalSince(stand) < 900 { return }
        laedt = true
        defer { laedt = false }
        var alle: [Ereignis] = []
        var fehlerListe: [String] = []
        await withTaskGroup(of: (KalenderKategorie, Result<[Ereignis], Error>).self) { g in
            for k in abos {
                g.addTask {
                    do { return (k, .success(try await Self.holen(k))) } catch { return (k, .failure(error)) }
                }
            }
            for await (k, r) in g {
                switch r {
                case .success(let e): alle += e
                case .failure(let e): fehlerListe.append("\(k.name): \(e.localizedDescription)")
                }
            }
        }
        // Dasselbe Ereignis kann in mehreren Kategorien stehen: nur einmal zeigen, Probe hat Vorrang.
        var gesehen: [String: Int] = [:]
        var eindeutig: [Ereignis] = []
        for e in alle.sorted(by: { $0.istProbe && !$1.istProbe }) {
            let schluessel = e.titel + "|" + Tag.iso(e.beginn)
            if gesehen[schluessel] == nil { gesehen[schluessel] = eindeutig.count; eindeutig.append(e) }
        }
        ereignisse = eindeutig.sorted { $0.beginn < $1.beginn }
        stand = Date()
        geladenVon = urls
        fehler = fehlerListe.isEmpty ? nil : "Nicht geladen: " + fehlerListe.joined(separator: "; ")
    }

    nonisolated static func holen(_ k: KalenderKategorie) async throws -> [Ereignis] {
        var s = k.url.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("webcal://") { s = "https://" + s.dropFirst(9) }
        guard let url = URL(string: s), url.scheme == "https" else {
            throw NSError(domain: "SchulApp", code: 1, userInfo: [NSLocalizedDescriptionKey: "ungültiger Link"])
        }
        var r = URLRequest(url: url)
        r.timeoutInterval = 30
        r.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, resp) = try await URLSession.shared.data(for: r)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 {
            throw NSError(domain: "SchulApp", code: h.statusCode, userInfo: [NSLocalizedDescriptionKey: "Fehler \(h.statusCode), Link noch gültig?"])
        }
        let text = String(decoding: data, as: UTF8.self)
        guard text.contains("BEGIN:VCALENDAR") else {
            throw NSError(domain: "SchulApp", code: 2, userInfo: [NSLocalizedDescriptionKey: "kein Kalender unter dem Link"])
        }
        return parse(text).map {
            var e = $0
            e.kategorie = k.name
            e.istProbe = k.istProbe
            e.jahrgang = k.jahrgang
            e.farbe = k.farbe ?? (k.istProbe ? "rot" : "orange")
            return e
        }
    }

    /// Termine an einem Tag – mehrtägige Termine erscheinen an jedem Tag, den sie umfassen.
    func ereignisse(am tag: Date) -> [Ereignis] {
        let t = Tag.start(tag)
        return ereignisse.filter { e in
            let von = Tag.start(e.beginn)
            if t == von { return true }
            guard t > von, let ende = e.ende else { return false }
            // DTEND ist exklusiv: ganztägig bis 27.12. heißt letzter Tag 26.12.; bei Uhrzeiten zählt der Tag des Endes mit.
            let letzter = e.ganztags ? Tag.plus(Tag.start(ende), -1) : Tag.start(ende.addingTimeInterval(-1))
            return t <= letzter
        }
    }

    /// Klassenarbeiten aus dem Schulmanager, optional nur für den Jahrgang einer Klasse.
    func klassenarbeiten(jahrgang: Int? = nil) -> [Ereignis] {
        ereignisse.filter { $0.istProbe && (jahrgang == nil || $0.jahrgang == nil || $0.jahrgang == jahrgang) }
    }

    // MARK: ICS lesen (RFC 5545, nur was der Schulmanager liefert)

    nonisolated static func parse(_ ics: String) -> [Ereignis] {
        // Zeilen entfalten: Folgezeilen beginnen mit Leerzeichen oder Tab.
        var zeilen: [String] = []
        for roh in ics.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false) {
            if let f = roh.first, f == " " || f == "\t", !zeilen.isEmpty { zeilen[zeilen.count - 1] += roh.dropFirst() }
            else { zeilen.append(String(roh)) }
        }
        var out: [Ereignis] = []
        var akt: [String: (params: String, wert: String)]?
        for z in zeilen {
            if z == "BEGIN:VEVENT" { akt = [:]; continue }
            if z == "END:VEVENT" {
                if let e = akt, let start = e["DTSTART"], let d = datum(start.wert, params: start.params) {
                    let ganz = start.params.contains("VALUE=DATE") || start.wert.count == 8
                    var ev = Ereignis(id: (e["UID"]?.wert ?? UUID().uuidString) + start.wert,
                                      titel: text(e["SUMMARY"]?.wert ?? "Termin"),
                                      beginn: d, ganztags: ganz, ort: text(e["LOCATION"]?.wert ?? ""))
                    if let ende = e["DTEND"] { ev.ende = datum(ende.wert, params: ende.params) }
                    out.append(ev)
                }
                akt = nil
                continue
            }
            guard akt != nil, let doppel = z.firstIndex(of: ":") else { continue }
            let kopf = z[..<doppel]
            let name = kopf.split(separator: ";").first.map(String.init) ?? ""
            let params = kopf.contains(";") ? String(kopf[kopf.index(after: kopf.firstIndex(of: ";")!)...]) : ""
            akt?[name.uppercased()] = (params, String(z[z.index(after: doppel)...]))
        }
        return out.sorted { $0.beginn < $1.beginn }
    }

    nonisolated static func text(_ s: String) -> String {
        s.replacingOccurrences(of: "\\n", with: " ").replacingOccurrences(of: "\\N", with: " ")
            .replacingOccurrences(of: "\\,", with: ",").replacingOccurrences(of: "\\;", with: ";")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }

    nonisolated static func datum(_ wert: String, params: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        if wert.count == 8 {
            f.dateFormat = "yyyyMMdd"
            f.timeZone = .current
        } else if wert.hasSuffix("Z") {
            f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
            f.timeZone = TimeZone(identifier: "UTC")
        } else {
            f.dateFormat = "yyyyMMdd'T'HHmmss"
            let tzid = params.split(separator: ";").first { $0.hasPrefix("TZID=") }.map { String($0.dropFirst(5)) }
            f.timeZone = tzid.flatMap(TimeZone.init(identifier:)) ?? TimeZone(identifier: "Europe/Berlin")
        }
        return f.date(from: wert)
    }
}
