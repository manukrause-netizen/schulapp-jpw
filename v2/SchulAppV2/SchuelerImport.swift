import SwiftUI

/// Liest Schülerlisten aus Text oder CSV (Excel, Numbers, Schulverwaltung) und erkennt die Spalten
/// anhand der Kopfzeile. Ohne Kopfzeile: eine Person pro Zeile („Nachname, Vorname“ oder „Vorname Nachname“).
enum SchuelerImport {
    enum Feld: String, CaseIterable {
        case nachname = "Nachname", vorname = "Vorname", name = "Name", geschlecht = "Geschlecht",
             geburtsdatum = "Geburtsdatum", strasse = "Straße", hausnummer = "Hausnummer", adresse = "Adresse",
             plz = "PLZ", ort = "Ort", plzOrt = "PLZ/Ort", telefon = "Telefon",
             adresseFrei = "Adresse (Erziehungsberechtigte)", religion = "Religion"
    }

    struct Ergebnis {
        var schueler: [Schueler]
        var erkannteSpalten: [String]
    }

    /// Spaltenüberschrift → Feld
    static func feld(_ kopf: String) -> Feld? {
        let k = kopf.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE"))
            .filter { $0.isLetter || $0.isNumber }
        switch k {
        case "nachname", "familienname", "zuname", "schulernachname": return .nachname
        case "vorname", "rufname", "vornamen", "schulervorname": return .vorname
        case "name", "schuler", "schulerin", "schulername", "schulerinschuler": return .name
        case "geschlecht", "gender", "mwd", "mw", "sex": return .geschlecht
        case "geburtsdatum", "geboren", "gebdatum", "geburtstag", "gebam", "geb": return .geburtsdatum
        case "strasse", "str", "strase": return .strasse
        case "hausnummer", "hausnr", "nr", "hnr": return .hausnummer
        case "adresse", "anschrift", "strassehausnummer", "strassenr": return .adresse
        case "plz", "postleitzahl": return .plz
        case "ort", "wohnort", "stadt", "gemeinde": return .ort
        case "plzort", "wohnortplz": return .plzOrt
        case "religion", "reli", "bekenntnis", "konfession", "religionsunterricht", "religionethik", "relethik", "rel": return .religion
        default:
            if k.hasPrefix("telefon") || k.hasPrefix("tel") || k.hasPrefix("handy") || k.hasPrefix("mobil")
                || k.hasPrefix("notfall") { return .telefon }
            // Zusammengesetzte Überschriften, z. B. „Straße Erziehungsberechtigter 1“, „PLZ (Erz.)“, „Wohnort Mutter“.
            // Beim Einlesen gilt jeweils die erste passende Spalte.
            if k.contains("geburt") || k.hasPrefix("gebdat") || k.hasPrefix("geboren") {
                return k.contains("ort") || k.contains("land") || k.contains("name") ? nil : .geburtsdatum
            }
            if k.contains("telefon") || k.contains("handy") || k.contains("mobil") { return .telefon }
            if (k.contains("plz") || k.contains("postleitzahl")) && k.contains("ort") { return .plzOrt }
            if k.contains("plz") || k.contains("postleitzahl") { return .plz }
            if k.contains("anschrift") || k.contains("adresse") { return .adresse }
            if k.contains("strasse") || k.contains("strase") || k.hasPrefix("str") {
                return k.contains("hausn") || k.contains("nr") ? .adresse : .strasse
            }
            if k.contains("hausnummer") || k.contains("hausnr") { return .hausnummer }
            if k.contains("wohnort") || k.hasPrefix("ort") { return .ort }
            if k.contains("erziehungsberecht") || k.contains("eltern") || k.contains("sorgeberecht") { return .adresseFrei }
            return nil
        }
    }

    /// Eine CSV-Zeile in Felder zerlegen (Anführungszeichen werden beachtet).
    static func felder(_ zeile: String, trenner: Character) -> [String] {
        var out: [String] = [], akt = "", inQuotes = false
        var it = Array(zeile), i = 0
        while i < it.count {
            let c = it[i]
            if c == "\"" {
                if inQuotes, i + 1 < it.count, it[i + 1] == "\"" { akt.append("\""); i += 1 }
                else { inQuotes.toggle() }
            } else if c == trenner && !inQuotes {
                out.append(akt.trimmingCharacters(in: .whitespaces)); akt = ""
            } else { akt.append(c) }
            i += 1
        }
        out.append(akt.trimmingCharacters(in: .whitespaces))
        it = []
        return out
    }

    static func datum(_ s: String) -> Date? {
        var t = s.trimmingCharacters(in: .whitespaces)
        // Uhrzeit abschneiden („04.03.2012 00:00“, „2012-03-04T00:00:00“).
        if let r = t.firstIndex(where: { $0 == " " || $0 == "T" }) { t = String(t[..<r]) }
        // Excel speichert Datumswerte als fortlaufende Zahl (Tage seit 30.12.1899).
        if let n = Double(t), n > 3000, n < 80000,
           let basis = Tag.cal.date(from: DateComponents(year: 1899, month: 12, day: 30)) {
            return Tag.plus(basis, Int(n))
        }
        for f in ["dd.MM.yyyy", "d.M.yyyy", "dd.MM.yy", "d.M.yy", "yyyy-MM-dd", "dd/MM/yyyy"] {
            let df = DateFormatter()
            df.locale = Locale(identifier: "de_DE")
            df.calendar = Tag.cal
            df.dateFormat = f
            df.isLenient = false
            if let d = df.date(from: t) {
                // „12.03.14“ → 2014, nicht 0014
                if Tag.cal.component(.year, from: d) < 100 { return Tag.cal.date(byAdding: .year, value: 2000, to: d) }
                return Tag.start(d)
            }
        }
        return nil
    }

    /// Bekenntnis bzw. Religionsunterricht aus der Schulverwaltung, z. B. „RK“, „ev“, „Ethik“, „ohne“.
    static func religion(_ s: String) -> String? {
        let k = s.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE")).filter(\.isLetter)
        if k.hasPrefix("rk") || k.hasPrefix("kath") || k.hasPrefix("rom") { return "Katholische Religionslehre" }
        if k.hasPrefix("ev") || k.hasPrefix("prot") || k.hasPrefix("luth") { return "Evangelische Religionslehre" }
        if k.hasPrefix("orth") { return "Orthodoxe Religionslehre" }
        if k.hasPrefix("isl") || k == "iu" { return "Islamischer Unterricht" }
        if k.hasPrefix("eth") || k.hasPrefix("ohne") || k == "ob" || k == "konfessionslos" { return "Ethik" }
        return nil
    }

    static func geschlecht(_ s: String) -> String? {
        switch s.lowercased().trimmingCharacters(in: .whitespaces) {
        case "m", "männlich", "maennlich", "junge", "j": return "männlich"
        case "w", "weiblich", "mädchen", "maedchen", "f": return "weiblich"
        case "d", "divers", "x": return "divers"
        default: return nil
        }
    }

    /// Adresse aus einem Freitext, z. B. „Frau Erika Muster, Musterweg 3, 97531 Musterort“
    /// oder „Musterweg 3 97531 Musterort“. Name davor wird ignoriert.
    static func freieAdresse(_ s: String) -> (strasse: String?, nr: String?, plz: String?, ort: String?) {
        let t = s.replacingOccurrences(of: "\n", with: ", ").trimmingCharacters(in: .whitespaces)
        guard let r = t.range(of: #"\b\d{5}\b"#, options: .regularExpression) else {
            let (st, nr) = strasseUndNummer(t)
            return nr == nil ? (nil, nil, nil, nil) : (st, nr, nil, nil)
        }
        let plz = String(t[r])
        var ort = String(t[r.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: " ,;"))
        if let k = ort.firstIndex(where: { $0 == "," || $0 == ";" }) { ort = String(ort[..<k]) }
        let vorher = String(t[..<r.lowerBound]).trimmingCharacters(in: CharacterSet(charactersIn: " ,;"))
        // Letzter Abschnitt vor der PLZ ist die Straße (davor steht evtl. ein Name).
        let teil = vorher.components(separatedBy: CharacterSet(charactersIn: ",;")).last?
            .trimmingCharacters(in: .whitespaces) ?? ""
        let (st, nr) = strasseUndNummer(teil)
        return (st.isEmpty ? nil : st, nr, plz, ort.isEmpty ? nil : ort)
    }

    /// „Musterstraße 12a“ → („Musterstraße“, „12a“)
    static func strasseUndNummer(_ s: String) -> (String, String?) {
        let t = s.trimmingCharacters(in: .whitespaces)
        if let r = t.range(of: #"\s+(\d+\s?[a-zA-Z]?(\s?[-/]\s?\d+\s?[a-zA-Z]?)?)$"#, options: .regularExpression) {
            return (String(t[..<r.lowerBound]), String(t[r]).trimmingCharacters(in: .whitespaces))
        }
        return (t, nil)
    }

    static func lesen(_ text: String) -> Ergebnis {
        let alle = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !alle.isEmpty else { return Ergebnis(schueler: [], erkannteSpalten: []) }
        // Kopfzeile suchen (bei PDF oder Excel stehen oft Titelzeilen darüber).
        let istKopf: (String) -> Bool = { z in
            let f = [";", "\t", ","].flatMap { t in felder(z, trenner: Character(t)).map(feld) }
            return f.contains(.nachname) || f.contains(.vorname) || f.contains(.name)
        }
        let kopfIndex = alle.prefix(15).firstIndex(where: istKopf) ?? 0
        let zeilen = Array(alle[kopfIndex...])
        let erste = zeilen[0]
        let trenner: Character = [";", "\t", ","].max { a, b in
            erste.filter { $0 == a }.count < erste.filter { $0 == b }.count
        } ?? ";"
        var kopf = felder(erste, trenner: trenner).map(feld)
        // Spalte mit Geburtsdaten auch ohne passende Überschrift am Inhalt erkennen.
        if !kopf.contains(.geburtsdatum) {
            let proben = zeilen.dropFirst().prefix(30).map { felder($0, trenner: trenner) }
            for i in kopf.indices where kopf[i] == nil {
                let werte = proben.compactMap { i < $0.count ? $0[i] : nil }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                guard werte.count >= 2 else { continue }
                let treffer = werte.filter { w in
                    guard let d = datum(w) else { return false }
                    let j = Tag.cal.component(.year, from: d)
                    return j >= 1990 && j <= 2030
                }
                if Double(treffer.count) >= Double(werte.count) * 0.6 { kopf[i] = .geburtsdatum; break }
            }
        }
        let hatKopf = kopf.contains(.nachname) || kopf.contains(.vorname) || kopf.contains(.name)
        guard hatKopf else {
            return Ergebnis(schueler: sortiert(Schueler.ausText(text)), erkannteSpalten: ["Name (eine Person pro Zeile)"])
        }
        var liste: [Schueler] = []
        for z in zeilen.dropFirst() {
            let f = felder(z, trenner: trenner)
            var s = Schueler(vorname: "", nachname: "")
            var telefone: [String] = []
            for (i, feld) in kopf.enumerated() where i < f.count {
                let w = f[i].trimmingCharacters(in: .whitespaces)
                guard let feld, !w.isEmpty else { continue }
                switch feld {
                case .nachname: s.nachname = w
                case .vorname: s.vorname = w
                case .name:
                    if let n = Schueler.ausText(w).first { s.nachname = n.nachname; s.vorname = n.vorname }
                case .geschlecht: s.geschlecht = geschlecht(w)
                case .religion:
                    if let r = religion(w), let g = Faecher.gruppe(von: r) { s.setzeWahl(g, r) }
                case .geburtsdatum: s.geburtsdatum = datum(w)
                // Adresse: immer die erste in der Datei (weitere Spalten, z. B. 2. Erziehungsberechtigter, nicht überschreiben).
                case .strasse:
                    guard s.strasse == nil else { continue }
                    let (st, nr) = strasseUndNummer(w)
                    s.strasse = st
                    if s.hausnummer == nil { s.hausnummer = nr }
                case .hausnummer: if s.hausnummer == nil { s.hausnummer = w }
                case .adresse:
                    guard s.strasse == nil else { continue }
                    let a = freieAdresse(w)
                    if a.plz != nil || a.ort != nil {
                        s.strasse = a.strasse; s.hausnummer = a.nr
                        if s.plz == nil { s.plz = a.plz }
                        if s.ort == nil { s.ort = a.ort }
                    } else {
                        let (st, nr) = strasseUndNummer(w)
                        s.strasse = st; s.hausnummer = nr
                    }
                case .adresseFrei:
                    let a = freieAdresse(w)
                    guard s.strasse == nil, a.strasse != nil || a.plz != nil else { continue }
                    s.strasse = a.strasse; s.hausnummer = a.nr
                    if s.plz == nil { s.plz = a.plz }
                    if s.ort == nil { s.ort = a.ort }
                case .plz: if s.plz == nil { s.plz = w }
                case .ort: if s.ort == nil { s.ort = w }
                case .plzOrt:
                    guard s.plz == nil && s.ort == nil else { continue }
                    let teile = w.split(separator: " ", maxSplits: 1).map(String.init)
                    if teile.count == 2, teile[0].allSatisfy(\.isNumber) { s.plz = teile[0]; s.ort = teile[1] } else { s.ort = w }
                case .telefon:
                    // Excel lässt bei Zahlen die führende 0 weg (09521… → 9521…).
                    telefone.append(w.allSatisfy(\.isNumber) && !w.hasPrefix("0") ? "0" + w : w)
                }
            }
            s.telefon1 = telefone.first
            s.telefon2 = telefone.dropFirst().first
            if !s.vorname.isEmpty || !s.nachname.isEmpty { liste.append(s) }
        }
        var erkannt: [String] = []
        for f in kopf.compactMap({ $0 }) where !erkannt.contains(f.rawValue) { erkannt.append(f.rawValue) }
        return Ergebnis(schueler: sortiert(liste), erkannteSpalten: erkannt)
    }

    static func sortiert(_ l: [Schueler]) -> [Schueler] {
        l.sorted {
            let n = $0.nachname.localizedStandardCompare($1.nachname)
            return n == .orderedSame ? $0.vorname.localizedStandardCompare($1.vorname) == .orderedAscending : n == .orderedAscending
        }
    }
}

/// Vorschau vor dem Import: alle erkannten Schüler mit allen Daten, sortiert, einzeln abwählbar.
struct SchuelerImportVorschau: View {
    @Environment(\.dismiss) private var dismiss
    let ergebnis: SchuelerImport.Ergebnis
    let vorhanden: [Schueler]
    let uebernehmen: ([Schueler]) -> Void
    @State private var aus: Set<UUID> = []

    private func doppelt(_ s: Schueler) -> Bool {
        vorhanden.contains { $0.vorname == s.vorname && $0.nachname == s.nachname }
    }

    private func details(_ s: Schueler) -> String {
        var t: [String] = []
        if let g = s.geschlecht { t.append(g) }
        if let d = s.geburtsdatum { t.append("geb. " + d.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year())) }
        let adr = [[s.strasse, s.hausnummer].compactMap { $0 }.joined(separator: " "), [s.plz, s.ort].compactMap { $0 }.joined(separator: " ")]
            .filter { !$0.isEmpty }.joined(separator: ", ")
        if !adr.isEmpty { t.append(adr) }
        t += [s.telefon1, s.telefon2].compactMap { $0 }.map { "Tel. " + $0 }
        return t.joined(separator: " · ")
    }

    var body: some View {
        let neu = ergebnis.schueler.filter { !aus.contains($0.id) }
        NavigationStack {
            List {
                Section {
                    Text("Erkannte Spalten: " + ergebnis.erkannteSpalten.joined(separator: ", "))
                        .font(.callout).foregroundStyle(.secondary)
                }
                Section {
                    ForEach(ergebnis.schueler) { s in
                        let schon = doppelt(s)
                        Toggle(isOn: Binding(get: { !aus.contains(s.id) },
                                             set: { if $0 { aus.remove(s.id) } else { aus.insert(s.id) } })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).fontWeight(.semibold)
                                let d = details(s)
                                if !d.isEmpty { Text(d).font(.caption).foregroundStyle(.secondary) }
                                if schon { Text("Schon in der Klasse: fehlende Angaben (z. B. Geburtsdatum) werden ergänzt").font(.caption).foregroundStyle(Palette.kupfer) }
                            }
                        }
                    }
                } header: {
                    Text("\(ergebnis.schueler.count) Personen gefunden, \(neu.count) werden übernommen oder ergänzt")
                }
            }
            .navigationTitle("Import prüfen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("\(neu.count) übernehmen") { uebernehmen(neu); dismiss() }.disabled(neu.isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 560, idealWidth: 640, minHeight: 560, idealHeight: 720)
        #endif
    }
}
