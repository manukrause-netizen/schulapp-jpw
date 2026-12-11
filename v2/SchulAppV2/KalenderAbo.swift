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
    }

    @Published private(set) var ereignisse: [Ereignis] = []
    @Published private(set) var stand: Date?
    @Published private(set) var fehler: String?
    @Published private(set) var laedt = false
    private var geladenVon: String?

    func laden(_ link: String?, erzwingen: Bool = false) async {
        guard let link, !link.isEmpty else { ereignisse = []; fehler = nil; geladenVon = nil; return }
        if !erzwingen, geladenVon == link, let stand, Date().timeIntervalSince(stand) < 900 { return }
        var s = link.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("webcal://") { s = "https://" + s.dropFirst(9) }
        guard let url = URL(string: s), url.scheme == "https" else { fehler = "Der Abo-Link muss mit https:// oder webcal:// beginnen."; return }
        laedt = true
        defer { laedt = false }
        do {
            var r = URLRequest(url: url)
            r.timeoutInterval = 30
            r.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, resp) = try await URLSession.shared.data(for: r)
            if let h = resp as? HTTPURLResponse, h.statusCode != 200 {
                fehler = "Der Schulmanager antwortet mit Fehler \(h.statusCode). Ist der Abo-Link noch gültig?"
                return
            }
            let text = String(decoding: data, as: UTF8.self)
            guard text.contains("BEGIN:VCALENDAR") else { fehler = "Unter dem Link liegt kein Kalender."; return }
            ereignisse = Self.parse(text)
            stand = Date()
            geladenVon = link
            fehler = nil
        } catch {
            fehler = "Kalender konnte nicht geladen werden: \(error.localizedDescription)"
        }
    }

    func ereignisse(am tag: Date) -> [Ereignis] {
        ereignisse.filter { Tag.gleich($0.beginn, tag) }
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
                    out.append(Ereignis(id: (e["UID"]?.wert ?? UUID().uuidString) + start.wert,
                                        titel: text(e["SUMMARY"]?.wert ?? "Termin"),
                                        beginn: d, ganztags: ganz, ort: text(e["LOCATION"]?.wert ?? "")))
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
