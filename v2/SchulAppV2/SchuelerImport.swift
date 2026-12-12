import SwiftUI

/// Liest Schülerlisten aus Text oder CSV (Excel, Numbers, Schulverwaltung) und erkennt die Spalten
/// anhand der Kopfzeile. Ohne Kopfzeile: eine Person pro Zeile („Nachname, Vorname“ oder „Vorname Nachname“).
enum SchuelerImport {
    enum Feld: String, CaseIterable {
        case nachname = "Nachname", vorname = "Vorname", name = "Name", geschlecht = "Geschlecht",
             geburtsdatum = "Geburtsdatum", strasse = "Straße", hausnummer = "Hausnummer", adresse = "Adresse",
             plz = "PLZ", ort = "Ort", plzOrt = "PLZ/Ort", telefon = "Telefon"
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
        default:
            if k.hasPrefix("telefon") || k.hasPrefix("tel") || k.hasPrefix("handy") || k.hasPrefix("mobil")
                || k.hasPrefix("notfall") { return .telefon }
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
        let t = s.trimmingCharacters(in: .whitespaces)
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

    static func geschlecht(_ s: String) -> String? {
        switch s.lowercased().trimmingCharacters(in: .whitespaces) {
        case "m", "männlich", "maennlich", "junge", "j": return "männlich"
        case "w", "weiblich", "mädchen", "maedchen", "f": return "weiblich"
        case "d", "divers", "x": return "divers"
        default: return nil
        }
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
        let kopf = felder(erste, trenner: trenner).map(feld)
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
                case .geburtsdatum: s.geburtsdatum = datum(w)
                case .strasse:
                    let (st, nr) = strasseUndNummer(w)
                    s.strasse = st
                    if s.hausnummer == nil { s.hausnummer = nr }
                case .hausnummer: s.hausnummer = w
                case .adresse:
                    let (st, nr) = strasseUndNummer(w)
                    s.strasse = st; s.hausnummer = nr
                case .plz: s.plz = w
                case .ort: s.ort = w
                case .plzOrt:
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
        let neu = ergebnis.schueler.filter { !aus.contains($0.id) && !doppelt($0) }
        NavigationStack {
            List {
                Section {
                    Text("Erkannte Spalten: " + ergebnis.erkannteSpalten.joined(separator: ", "))
                        .font(.callout).foregroundStyle(.secondary)
                }
                Section {
                    ForEach(ergebnis.schueler) { s in
                        let schon = doppelt(s)
                        Toggle(isOn: Binding(get: { !aus.contains(s.id) && !schon },
                                             set: { if $0 { aus.remove(s.id) } else { aus.insert(s.id) } })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).fontWeight(.semibold)
                                let d = details(s)
                                if !d.isEmpty { Text(d).font(.caption).foregroundStyle(.secondary) }
                                if schon { Text("Schon in der Klasse, wird nicht doppelt angelegt").font(.caption).foregroundStyle(.orange) }
                            }
                        }
                        .disabled(schon)
                    }
                } header: {
                    Text("\(ergebnis.schueler.count) Personen gefunden, \(neu.count) werden übernommen")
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
