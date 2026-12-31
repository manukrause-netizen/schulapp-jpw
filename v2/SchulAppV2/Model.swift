import Foundation

/// Jeder Datensatz, der über die Sync-Datei abgeglichen wird.
/// Gelöschte Einträge bleiben als Löschvermerk erhalten, damit das Löschen auf allen Geräten ankommt.
protocol SyncRecord: Codable, Identifiable, Equatable where ID == UUID {
    var id: UUID { get }
    var geaendert: Date { get set }
    var geloescht: Bool { get set }
    /// Löschvermerk ohne Inhalt speichern (Datenschutz). Nein nur, wo Gelöschtes wiederhergestellt werden kann.
    static var loeschvermerkLeeren: Bool { get }
}

extension SyncRecord {
    static var loeschvermerkLeeren: Bool { true }

    /// Derselbe Eintrag ohne Inhalt: Nur ID, Änderungszeit und Löschvermerk bleiben aussagekräftig.
    /// Jedes Feld wird auf null bzw. einen leeren Wert gesetzt, soweit der Eintrag danach noch lesbar ist
    /// (Kennungen und Auswahlwerte, die leer nicht lesbar wären, bleiben stehen). Im Zweifel unverändert.
    func geleert() -> Self {
        let enc = SyncDocument.encoder(), dec = SyncDocument.decoder()
        guard let daten = try? enc.encode(self),
              var obj = (try? JSONSerialization.jsonObject(with: daten)) as? [String: Any] else { return self }
        func lesbar(_ o: [String: Any]) -> Self? {
            guard let d = try? JSONSerialization.data(withJSONObject: o) else { return nil }
            return try? dec.decode(Self.self, from: d)
        }
        func leer(_ v: Any) -> [Any] {
            var r: [Any] = [NSNull()]
            switch v {
            case is NSNull: return []
            case let n as NSNumber: r.append(CFGetTypeID(n) == CFBooleanGetTypeID() ? false as Any : 0 as Any)
            case is String: r.append("")
            case is [Any]: r.append([Any]())
            case is [String: Any]: r.append([String: Any]())
            default: break
            }
            return r
        }
        for k in obj.keys.sorted() where !["id", "geaendert", "geloescht"].contains(k) {
            guard let alt = obj[k] else { continue }
            var ersetzt = false
            for kandidat in leer(alt) {
                obj[k] = kandidat
                if lesbar(obj) != nil { ersetzt = true; break }
            }
            if !ersetzt { obj[k] = alt }
        }
        guard var neu = lesbar(obj) else { return self }
        neu.geaendert = geaendert
        neu.geloescht = geloescht
        return neu
    }
}

struct Klasse: SyncRecord {
    var id = UUID()
    var name: String
    var faecher: [String] = []
    /// Schülerinnen und Schüler der Klasse (nur Namen; liegt verschlüsselt in der Sync-Datei).
    var schueler: [Schueler]? = nil
    /// Ich bin Klassenleitung dieser Klasse (dann gibt es für sie das Modul Belehrungen).
    var klassenleitung: Bool? = nil
    /// Aus ByCS übernommene Klasse (Space „Klasse …“): ID der Klasse bei der Klassenleitung.
    var quelle: UUID? = nil
    /// Klassenleitung einer übernommenen Klasse (Empfänger der Notenlisten).
    var klassenleitungName: String? = nil
    var klassenleitungKonto: String? = nil
    /// Bei eigener Klassenleitung: eingeladene Lehrkräfte mit ihren Fächern.
    var lehrkraefte: [KlassenLehrkraft]? = nil
    var geaendert = Date()
    var geloescht = false

    /// ID, unter der die Klasse im ByCS-Drive geführt wird (bei übernommenen Klassen die der Klassenleitung).
    var byCSID: UUID { quelle ?? id }

    var schuelerSortiert: [Schueler] {
        (schueler ?? []).sorted {
            let n = $0.nachname.localizedStandardCompare($1.nachname)
            return n == .orderedSame ? $0.vorname.localizedStandardCompare($1.vorname) == .orderedAscending : n == .orderedAscending
        }
    }
}

/// Lehrkraft einer Klasse im ByCS-Verzeichnis (Konto-ID von ByCS-Drive).
struct KlassenLehrkraft: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var name: String
    var faecher: [String] = []
}

struct Schueler: Codable, Equatable, Hashable, Identifiable {
    /// Lese-Rechtschreib-Störung (LRS), isolierte Rechtschreibstörung (RS) oder Lesestörung (LS).
    enum Teilleistung: String, Codable, CaseIterable {
        case keine = "Keine", lrs = "LRS", rs = "RS", ls = "LS"
        init(from d: Decoder) throws {
            self = Teilleistung(rawValue: try d.singleValueContainer().decode(String.self)) ?? .keine
        }
        var langname: String {
            switch self {
            case .keine: return "Keine"
            case .lrs: return "LRS (Lese-Rechtschreib-Störung)"
            case .rs: return "RS (Rechtschreibstörung)"
            case .ls: return "LS (Lesestörung)"
            }
        }
    }

    /// Mögliche Angaben zum Geschlecht (gespeichert als Text, damit unbekannte Werte nichts kaputt machen).
    static let geschlechter = ["männlich", "weiblich", "divers"]

    /// Förderschwerpunkte (Bayern) für den Förderbedarf.
    static let foerderBereiche = [
        "Lernen", "Sprache", "Emotionale und soziale Entwicklung", "Geistige Entwicklung",
        "Körperliche und motorische Entwicklung", "Hören", "Sehen", "Autismus"
    ]

    var id = UUID()
    var vorname: String
    var nachname: String
    // Alle weiteren Angaben optional, damit ältere Sync-Dateien lesbar bleiben.
    var geschlecht: String? = nil
    var geburtsdatum: Date? = nil
    var telefon1: String? = nil
    var telefon2: String? = nil
    var strasse: String? = nil
    var hausnummer: String? = nil
    var plz: String? = nil
    var ort: String? = nil
    var medikamente: String? = nil
    var teilleistung: Teilleistung? = nil
    var notenaussetzung: Bool? = nil
    var foerderbedarf: Bool? = nil
    var foerderbereiche: [String]? = nil
    var dyskalkulie: Bool? = nil
    var sonstiges: String? = nil
    /// Fächerwahl: Gruppe (Faecher.Wahlgruppe.id) → gewähltes Fach, z. B. "religion" → "Evangelische Religionslehre".
    var faecherWahl: [String: String]? = nil
    /// Konto-ID im ByCS-Verzeichnis (bei Import aus einer ByCS-Klassengruppe).
    var bycs: String? = nil

    var name: String { "\(nachname), \(vorname)" }

    /// Name aus dem ByCS-Verzeichnis: „Nachname, Vorname“ oder „Vorname Nachname“.
    static func ausByCS(_ anzeige: String, id: String) -> Schueler {
        let t = anzeige.trimmingCharacters(in: .whitespaces)
        if let k = t.firstIndex(of: ",") {
            return Schueler(vorname: t[t.index(after: k)...].trimmingCharacters(in: .whitespaces),
                            nachname: t[..<k].trimmingCharacters(in: .whitespaces), bycs: id)
        }
        var teile = t.split(separator: " ").map(String.init)
        let nach = teile.count > 1 ? teile.removeLast() : t
        return Schueler(vorname: teile.joined(separator: " "), nachname: nach, bycs: id)
    }

    /// Gewähltes Fach einer Wahlgruppe (nil = nicht festgelegt).
    func wahl(_ g: Faecher.Wahlgruppe) -> String? { faecherWahl?[g.id] }

    mutating func setzeWahl(_ g: Faecher.Wahlgruppe, _ fach: String?) {
        var w = faecherWahl ?? [:]
        w[g.id] = fach
        faecherWahl = w.isEmpty ? nil : w
    }

    /// Hat dieses Kind das Fach? Fächer einer Wahlgruppe nur, wenn sie gewählt sind (ohne Wahl: alle).
    func belegt(_ fach: String) -> Bool {
        guard let g = Faecher.gruppe(von: fach), let w = wahl(g) else { return true }
        return w == fach
    }

    /// Kurzform der Fächerwahl, z. B. „ev · TE · Ku“.
    var faecherKurz: String {
        Faecher.wahlgruppen.compactMap { g in wahl(g).map(Faecher.kurz) }.joined(separator: " · ")
    }

    /// Kurze Hinweise für die Liste, z. B. „LRS · Notenaussetzung · Medikamente“.
    var kurzinfo: [String] {
        var t: [String] = []
        if let tl = teilleistung, tl != .keine { t.append(tl.rawValue + (notenaussetzung == true ? " mit Notenaussetzung" : "")) }
        if dyskalkulie == true { t.append("Dyskalkulie") }
        if foerderbedarf == true { t.append("Förderbedarf") }
        if !(medikamente ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { t.append("Medikamente") }
        return t
    }

    /// Kürzel für Kacheln und Notenlisten, z. B. „LRS NA“, „Dysk“, „SPF“, „Med“.
    var kuerzel: [String] {
        var t: [String] = []
        if let tl = teilleistung, tl != .keine { t.append(tl.rawValue + (notenaussetzung == true ? " NA" : "")) }
        if dyskalkulie == true { t.append("Dysk") }
        if foerderbedarf == true { t.append("SPF") }
        if !(medikamente ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { t.append("Med") }
        return t
    }

    /// Erklärung der Kürzel (Tooltip).
    static let kuerzelLegende = "NA = Notenaussetzung · Dysk = Dyskalkulie · SPF = sonderpädagogischer Förderbedarf · Med = Medikamente"

    /// Liest eingefügte Namen: eine Person pro Zeile, „Nachname, Vorname“ oder „Vorname Nachname“
    /// (auch durch Tabulator getrennt, z. B. aus einer Tabelle kopiert).
    static func ausText(_ text: String) -> [Schueler] {
        text.components(separatedBy: .newlines).compactMap { roh in
            let z = roh.replacingOccurrences(of: "\"", with: "").trimmingCharacters(in: .whitespaces)
            guard !z.isEmpty else { return nil }
            // Kopfzeile einer Tabelle (z. B. „Nachname;Vorname“) überspringen.
            let klein = z.lowercased()
            if klein.contains("nachname") || klein.contains("vorname") || klein == "name" { return nil }
            if let trenner = [";", "\t", ","].first(where: { z.contains($0) }) {
                let t = z.components(separatedBy: trenner).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                guard let erstes = t.first else { return nil }
                return Schueler(vorname: t.count > 1 ? t[1] : "", nachname: erstes)
            }
            var teile = z.split(separator: " ").map(String.init)
            let nach = teile.count > 1 ? teile.removeLast() : ""
            return Schueler(vorname: teile.joined(separator: " "), nachname: nach.isEmpty ? z : nach)
        }
    }
}

/// Abhakliste einer Klasse, z. B. „Elternbrief Skilager zurück“ oder „Geld Wandertag“.
struct Liste: SyncRecord {
    var id = UUID()
    var klasse: UUID
    var titel: String
    var erstellt = Date()
    /// Schüler-ID → abgehakt
    var haken: [String: Bool] = [:]
    /// Schüler-ID → kurze Notiz (z. B. Betrag)
    var notizen: [String: String]? = nil
    var archiviert: Bool? = nil
    var geaendert = Date()
    var geloescht = false
}

/// Lernbereich der Stoffverteilung (LehrplanPLUS) für eine Klasse und ein Fach.
struct Lernbereich: SyncRecord {
    var id = UUID()
    var klasse: UUID
    var fach: String
    var nr: Int
    var titel: String
    var stunden: Int? = nil
    var vonKW: Int? = nil
    var bisKW: Int? = nil
    var erledigtAm: Date? = nil
    var notiz: String = ""
    var geaendert = Date()
    var geloescht = false
}

/// Eintrag zu einer einzelnen Unterrichtsstunde an einem Datum (Thema, Inhalt, Ausfall).
/// Mit `abweichend` gelten Klasse/Fach nur für diese Stunde, der feste Stundenplan bleibt unverändert.
struct StundenPlanung: SyncRecord {
    struct Phase: Codable, Equatable, Hashable, Identifiable {
        var id = UUID()
        var name: String
        var minuten: Int
        var text: String
    }
    var id = UUID()
    var klasse: UUID
    var fach: String
    var datum: Date
    var stunde: Int
    var thema: String = ""
    var ziel: String = ""
    var lernbereich: UUID? = nil
    var verlauf: [Phase] = []
    var material: String = ""
    var notiz: String = ""
    var gehalten: Bool = false
    var ausgefallen: Bool = false
    /// Stundeninhalt (seit dem Stundenplan-Umbau 11.12.2026).
    var inhalt: String? = nil
    /// true: Klasse/Fach weichen nur an diesem Tag vom festen Stundenplan ab (oder Zusatzstunde).
    var abweichend: Bool? = nil
    /// Weitere Klassen in dieser Stunde (nur wenn abweichend).
    var weitereKlassen: [UUID]? = nil
    /// Weitere Fächer in dieser Stunde (nur wenn abweichend), z. B. ES + TE parallel.
    var weitereFaecher: [String]? = nil
    var geaendert = Date()
    var geloescht = false

    /// Was beim Übertragen auf die nächste Stunde mitwandert.
    struct Inhalt: Equatable {
        var thema = "", inhalt = "", ziel = "", material = "", notiz = ""
        var verlauf: [Phase] = []
        var lernbereich: UUID? = nil
        var istLeer: Bool { self == Inhalt() }
    }

    var inhaltsTeil: Inhalt {
        get { Inhalt(thema: thema, inhalt: inhalt ?? "", ziel: ziel, material: material, notiz: notiz, verlauf: verlauf, lernbereich: lernbereich) }
        set {
            thema = newValue.thema; inhalt = newValue.inhalt.isEmpty ? nil : newValue.inhalt
            ziel = newValue.ziel; material = newValue.material; notiz = newValue.notiz
            verlauf = newValue.verlauf; lernbereich = newValue.lernbereich
        }
    }
}

/// „Sonstige Tätigkeit“ an einem Tag: Elterngespräch, Vertretung oder andere Aufgabe.
struct Taetigkeit: SyncRecord {
    enum Art: String, Codable, CaseIterable {
        case elterngespraech = "Elterngespräch", vertretung = "Vertretung", sonstiges = "Sonstiges"
        init(from d: Decoder) throws {
            self = Art(rawValue: try d.singleValueContainer().decode(String.self)) ?? .sonstiges
        }
        var symbol: String {
            switch self {
            case .elterngespraech: return "person.2"
            case .vertretung: return "arrow.left.arrow.right"
            case .sonstiges: return "ellipsis.circle"
            }
        }
    }
    var id = UUID()
    var datum: Date
    var art: Art
    var text: String = ""
    /// Stunde (0 = 1. Stunde), z. B. bei Vertretungen; nil = ohne Stunde.
    var stunde: Int? = nil
    /// Letzte Stunde (z. B. Vertretung 3.–4. Stunde); nil = nur eine Stunde.
    var bisStunde: Int? = nil
    var geaendert = Date()
    var geloescht = false

    /// „3. Std.“ oder „3.–4. Std.“
    var stundenText: String? {
        guard let s = stunde else { return nil }
        if let b = bisStunde, b > s { return "\(s + 1).–\(b + 1). Std." }
        return "\(s + 1). Std."
    }
}

/// Note einer Schülerin / eines Schülers (Gewichtung: Probe 2- oder 3-fach, Kurzprobe und Mündlich 1-fach, Sonstiges 0,5-fach).
struct Note: SyncRecord {
    enum Art: String, Codable, CaseIterable {
        case probe = "Probe", kurzprobe = "Kurzprobe", muendlich = "Mündlich", sonstiges = "Sonstiges"
        init(from d: Decoder) throws {
            self = Art(rawValue: try d.singleValueContainer().decode(String.self)) ?? .sonstiges
        }
        /// Kürzel für Spaltenköpfe der Notentabelle.
        var kurz: String {
            switch self {
            case .probe: return "P"
            case .kurzprobe: return "KP"
            case .muendlich: return "M"
            case .sonstiges: return "S"
            }
        }
        func gewicht(probe: Int) -> Double {
            switch self {
            case .probe: return Double(probe)
            case .kurzprobe, .muendlich: return 1
            case .sonstiges: return 0.5
            }
        }
    }
    var id = UUID()
    var klasse: UUID
    var schueler: UUID
    var fach: String
    var art: Art
    var note: Int
    var datum: Date
    var thema: String = ""
    /// Zugehöriger Leistungsnachweis (Spalte der Notentabelle); nil = Einzelnote.
    var nachweis: UUID? = nil
    /// Beim Eintragen gewählte Gewichtung; nil = Standard der Art.
    var gewicht: Double? = nil
    /// Von einer Fachlehrkraft per Notenliste geschickt (Name); nil = selbst eingetragen.
    var von: String? = nil
    var geaendert = Date()
    var geloescht = false

    func faktor(probe: Int) -> Double { gewicht ?? art.gewicht(probe: probe) }

    /// Wählbare Gewichtungen beim Eintragen.
    static let gewichte: [Double] = [0.5, 1, 2, 3]
    static func gewichtText(_ g: Double) -> String {
        g == 0.5 ? "0,5-fach" : "\(Int(g))-fach"
    }
}

/// Leistungsnachweis einer Klasse in einem Fach (z. B. Probe vom 12.03.) = eine Spalte der Notentabelle.
struct Leistungsnachweis: SyncRecord {
    var id = UUID()
    var klasse: UUID
    var fach: String
    var art: Note.Art
    var datum: Date
    var thema: String = ""
    /// Beim Eintragen gewählte Gewichtung; nil = Standard der Art.
    var gewicht: Double? = nil
    /// Von einer Fachlehrkraft per Notenliste geschickt (Name); nil = selbst eingetragen.
    var von: String? = nil
    var geaendert = Date()
    var geloescht = false
}

/// Beobachtung, Notiz, Elterngespräch oder vergessene Hausaufgabe zu einer Schülerin / einem Schüler.
struct SchuelerEintrag: SyncRecord {
    enum Art: String, Codable, CaseIterable {
        case hausaufgabe = "Hausaufgabe vergessen", arbeitsverhalten = "Arbeitsverhalten", mitarbeit = "Mitarbeit",
             sozialverhalten = "Sozialverhalten", elterngespraech = "Elterngespräch", notiz = "Notiz"
        init(from d: Decoder) throws {
            self = Art(rawValue: try d.singleValueContainer().decode(String.self)) ?? .notiz
        }
        var symbol: String {
            switch self {
            case .hausaufgabe: return "pencil.slash"
            case .arbeitsverhalten: return "brain.head.profile"
            case .mitarbeit: return "hand.raised"
            case .sozialverhalten: return "person.2"
            case .elterngespraech: return "bubble.left.and.bubble.right"
            case .notiz: return "note.text"
            }
        }
    }
    var id = UUID()
    var klasse: UUID
    var schueler: UUID
    var art: Art
    var datum: Date
    var fach: String = ""
    var text: String = ""
    /// Vergessene Hausaufgabe wurde nachgereicht (am …).
    var nachgereicht: Date? = nil
    var geaendert = Date()
    var geloescht = false
}

struct Hausaufgabe: SyncRecord {
    var id = UUID()
    var klasse: UUID
    var fach: String
    var text: String
    var gestellt: Date
    var faellig: Date
    var kontrolliert: Bool? = false
    /// Schüler-ID → hat vorgezeigt
    var vorgezeigt: [String: Bool]? = nil
    /// Schüler-ID → zählt bei dieser Hausaufgabe nicht (z. B. krank): kein Eintrag „vergessen“.
    var ausgenommen: [String: Bool]? = nil
    /// Kontrolle bewusst ausgelassen: Niemand bekommt einen Eintrag.
    var ausgelassen: Bool? = nil
    var geaendert = Date()
    var geloescht = false
}

/// Eine Stunde im Wochen-Stundenplan (Mo = 1 … Fr = 5, Stunde 0 = 1. Stunde).
struct PlanStunde: SyncRecord {
    var id = UUID()
    var wochentag: Int
    var stunde: Int
    var klasse: UUID
    var fach: String
    var raum: String = ""
    /// Weitere Klassen in derselben Stunde (z. B. Sport 8a + 9a).
    var weitereKlassen: [UUID]? = nil
    /// Weitere Fächer in derselben Stunde (z. B. Wahlpflicht ES + TE). Ältere Einträge haben nur `fach`.
    var weitereFaecher: [String]? = nil
    var geaendert = Date()
    var geloescht = false

    var alleKlassen: [UUID] { [klasse] + (weitereKlassen ?? []) }
    var alleFaecher: [String] { [fach] + (weitereFaecher ?? []) }
}

/// Eine Stunde im Klassenstundenplan (Stundenplan der Schüler einer Klasse, alle Fächer und Lehrkräfte).
/// Wird über die Klassendatei im ByCS-Drive an das Schülerheft übertragen. Keine Schülerdaten.
struct KlassenStunde: SyncRecord {
    var id = UUID()
    var klasse: UUID
    /// Mo = 1 … Fr = 5
    var wochentag: Int
    /// 0 = 1. Stunde
    var stunde: Int
    var fach: String
    var weitereFaecher: [String]? = nil
    /// Name der Lehrkraft, wie er im Schülerheft stehen soll (z. B. „Hr. Krause“).
    var lehrkraft: String = ""
    var raum: String = ""
    var geaendert = Date()
    var geloescht = false

    var alleFaecher: [String] { [fach] + (weitereFaecher ?? []) }
}

/// Eigener Termin im Kalender. Nur in der eigenen SchulApp sichtbar, Termine für alle stehen im Schulmanager.
struct Termin: SyncRecord {
    enum Wiederholung: String, Codable, CaseIterable {
        case keine = "Nie", schultaeglich = "Jeden Schultag", woechentlich = "Jede Woche",
             zweiwoechentlich = "Alle 2 Wochen", monatlich = "Jeden Monat", jaehrlich = "Jedes Jahr"
        init(from d: Decoder) throws {
            self = Wiederholung(rawValue: try d.singleValueContainer().decode(String.self)) ?? .keine
        }
    }

    var id = UUID()
    var titel: String
    var datum: Date
    var uhrzeit: Date?
    var notiz: String = ""
    var wiederholung: Wiederholung? = nil
    var wiederholungBis: Date? = nil
    var ferienAuslassen: Bool? = nil
    /// Einzelne Tage einer Reihe, die ausgelassen (oder als eigener Termin geändert) wurden.
    var ausnahmen: [Date]? = nil
    var geaendert = Date()
    var geloescht = false

    /// Findet der Termin (oder eine Wiederholung davon) an diesem Tag statt?
    func findetStatt(am tag: Date) -> Bool {
        let t = Tag.start(tag), start = Tag.start(datum)
        guard t >= start else { return false }
        if let bis = wiederholungBis, t > Tag.start(bis) { return false }
        if let a = ausnahmen, a.contains(where: { Tag.gleich($0, t) }) { return false }
        let w = wiederholung ?? .keine
        if w == .keine { return t == start }
        if t != start, ferienAuslassen ?? true, Schuljahr.ferien(am: t) != nil { return false }
        let cal = Tag.cal
        switch w {
        case .keine: return t == start
        case .schultaeglich: return t == start || Schuljahr.istSchultag(t)
        case .woechentlich, .zweiwoechentlich:
            let tage = cal.dateComponents([.day], from: start, to: t).day ?? 0
            return tage % (w == .woechentlich ? 7 : 14) == 0
        case .monatlich: return cal.component(.day, from: t) == cal.component(.day, from: start)
        case .jaehrlich:
            return cal.component(.day, from: t) == cal.component(.day, from: start)
                && cal.component(.month, from: t) == cal.component(.month, from: start)
        }
    }
}

/// To-do der Lehrkraft.
struct Aufgabe: SyncRecord {
    var id = UUID()
    var text: String
    var erledigt = false
    var faellig: Date?
    var geaendert = Date()
    var geloescht = false
}

/// Persönliche Einstellungen, die auf allen Geräten gleich sein sollen.
struct Einstellungen: Codable, Equatable {
    /// Einzelner Abo-Link (alle Kategorien), falls keine Kategorien eingefügt wurden.
    var kalenderAbo: String?
    /// Einzelne Kategorien des Schulmanager-Kalenders mit eigenem Abo-Link.
    var kalenderKategorien: [KalenderKategorie]?
    /// Farbe der eigenen Termine im Kalender (Schlüssel aus KalenderFarbe).
    var eigeneTerminFarbe: String?
    /// Eigene Stundenzeiten (nil = Standard aus Schuljahr.standardStunden).
    var stundenzeiten: [StundenZeit]?
    /// Eigene Pausen (nil = Standard aus Schuljahr.standardPausen).
    var pausen: [Pause]?
    /// Eigene Farben je Fach (Fach → Schlüssel aus KalenderFarbe).
    var fachFarben: [String: String]?
    /// Gewicht einer Probe (2- oder 3-fach), nil = 2.
    var probenGewicht: Int?
    /// Gewicht einer Probe je Klasse und Fach (Schlüssel „Klassen-ID|Fach“), sonst probenGewicht.
    var probenGewichtJe: [String: Int]?
    /// Reihenfolge und ausgeblendete Karten auf „Heute“ bzw. Module in der Seitenleiste.
    var heuteReihenfolge: [String]?
    var heuteAus: [String]?
    /// Eigene Direktlinks der Heute-Kachel (nil = Voreinstellung, siehe Direktlink.standard).
    var direktlinks: [Direktlink]?
    var modulReihenfolge: [String]?
    var moduleAus: [String]?
    /// Schule, Schulleitung, Zeugnisdaten und „-/-“ für die Zeugniserstellung.
    var zeugnis: ZeugnisVorgaben?
    /// Schüler-App: eigene Kennung der Lehrkraft (Dateiname im Klassen-Space) und angezeigter Name.
    var schuelerApp: SchuelerAppEinstellungen?
    /// Logo der Schule für Exporte (PNG, verkleinert), siehe Schulprofil.swift.
    var schulLogo: Data?
    var geaendert = Date(timeIntervalSince1970: 0)

    /// Die Abos, die tatsächlich geladen werden.
    var aktiveAbos: [KalenderKategorie] {
        if let k = kalenderKategorien, !k.isEmpty { return k.filter(\.aktiv) }
        if let a = kalenderAbo, !a.isEmpty { return [KalenderKategorie(name: "Schulmanager", url: a, aktiv: true)] }
        return []
    }
}

/// Einstellungen für die Schüler-App „Mein Hausaufgabenheft“ (Klassen-Spaces „Hausaufgaben <Klasse>“ im ByCS-Drive).
struct SchuelerAppEinstellungen: Codable, Equatable {
    /// Zufällige Kennung, gleich auf allen Geräten der Lehrkraft; Dateiname „<kennung>.json“ im Klassen-Space.
    var kennung: String
    /// Name, den die Schüler bei den Hausaufgaben sehen (z. B. „Hr. Krause“); leer = keiner.
    var name: String = ""
    /// Hausaufgaben automatisch in die Klassen-Spaces schreiben.
    var aktiv: Bool = true

    static func neu() -> SchuelerAppEinstellungen {
        let z = Array("abcdefghijkmnpqrstuvwxyz23456789")
        return SchuelerAppEinstellungen(kennung: "lk-" + String((0..<10).map { _ in z.randomElement()! }))
    }
}

/// Selbst benannter Link für die Heute-Kachel „Direktlinks“.
struct Direktlink: Codable, Equatable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var url: String

    static let standard: [Direktlink] = [
        Direktlink(name: "ByCS Dashboard", url: "https://portal.bycs.de/index.html"),
        Direktlink(name: "Schulmanager", url: "https://login.schulmanager-online.de/#/dashboard"),
        Direktlink(name: "Authega", url: "https://www.authega.bayern.de/gate/web/ui/lff/login/basis"),
    ]

    /// Adresse zum Öffnen; ohne „https://“ eingegebene Adressen werden ergänzt.
    var adresse: URL? {
        let t = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        return URL(string: t.contains("://") ? t : "https://" + t)
    }
}

/// Beginn und Ende einer Unterrichtsstunde in Minuten seit Mitternacht.
struct StundenZeit: Codable, Equatable, Hashable {
    var beginn: Int
    var ende: Int
}

/// Pause oder Mittagspause (Minuten seit Mitternacht).
struct Pause: Codable, Hashable, Identifiable {
    var id = UUID()   // nur für die Anzeige, wird nicht gespeichert
    var name: String
    var beginn: Int
    var ende: Int

    enum CodingKeys: String, CodingKey { case name, beginn, ende }
    init(name: String, beginn: Int, ende: Int) { self.name = name; self.beginn = beginn; self.ende = ende }
    static func == (a: Pause, b: Pause) -> Bool { a.name == b.name && a.beginn == b.beginn && a.ende == b.ende }
    func hash(into h: inout Hasher) { h.combine(name); h.combine(beginn); h.combine(ende) }
}

/// Eine Kategorie des Schulmanager-Kalenders, z. B. „7 Klassenarbeiten“ oder „Veranstaltungen“.
struct KalenderKategorie: Codable, Equatable, Hashable, Identifiable {
    var name: String
    var url: String
    var aktiv: Bool
    /// Farbe im Kalender (Schlüssel aus KalenderFarbe), nil = Standard.
    var farbe: String?
    var id: String { url }

    /// „7 Klassenarbeiten“ → 7. Klassenarbeiten erscheinen in der App als Probentermine.
    var jahrgang: Int? { istProbe ? Int(name.prefix { $0.isNumber }) : nil }
    var istProbe: Bool { name.localizedCaseInsensitiveContains("Klassenarbeit") || name.localizedCaseInsensitiveContains("Probe") }
    var istFerien: Bool { name.localizedCaseInsensitiveContains("Ferien") || name.localizedCaseInsensitiveContains("Feiertag") }

    /// Liest die Liste „Adressen für das Abonnement“ aus dem Schulmanager (einfach den ganzen Text einfügen).
    /// Ferien/Feiertage sind aus, weil die App die Ferien selbst kennt. Klassenarbeiten nur für die
    /// Jahrgangsstufen der eigenen Klassen (wenn Klassen angelegt sind).
    static func ausText(_ text: String, eigeneJahrgaenge: Set<Int>) -> [KalenderKategorie] {
        let zeilen = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        var out: [KalenderKategorie] = []
        var letzterName: String?
        for z in zeilen where !z.isEmpty && !z.hasPrefix("```") {
            if let r = z.range(of: #"(https|webcal)://\S+"#, options: .regularExpression) {
                let url = String(z[r])
                let name = letzterName ?? "Schulmanager"
                if !out.contains(where: { $0.url == url }) {
                    out.append(KalenderKategorie(name: name, url: url, aktiv: true))
                }
                letzterName = nil
            } else {
                letzterName = z
            }
        }
        // Gibt es einzelne Kategorien, fällt der Sammel-Link weg (sonst wäre alles doppelt).
        if out.count > 1 { out.removeAll { $0.name.localizedCaseInsensitiveContains("alle Kategorien") } }
        if out.count > 1 {
            for i in out.indices {
                if out[i].istFerien { out[i].aktiv = false }
                // Klassenarbeiten rot, die übrigen Kategorien bekommen der Reihe nach eigene Farben.
                let uebrige = out[..<i].filter { !$0.istProbe }.count
                out[i].farbe = out[i].istProbe ? "rot" : KalenderFarbe.reihe[uebrige % KalenderFarbe.reihe.count]
                if let j = out[i].jahrgang, !eigeneJahrgaenge.isEmpty { out[i].aktiv = eigeneJahrgaenge.contains(j) }
            }
        }
        return out
    }
}

extension Klasse {
    /// „7a“ → 7, „M10“ → 10
    var jahrgang: Int? { Int(name.filter(\.isNumber)) }
}

struct Probe: SyncRecord {
    enum Art: String, Codable, CaseIterable {
        case probe = "Probe", kurzprobe = "Kurzprobe", sonstiges = "Sonstiges"
        /// Unbekannte Werte (z. B. aus einer neueren App-Version) werden als „Sonstiges“ gelesen.
        init(from d: Decoder) throws {
            self = Art(rawValue: try d.singleValueContainer().decode(String.self)) ?? .sonstiges
        }
    }
    var id = UUID()
    var klasse: UUID
    var fach: String
    var art: Art
    var datum: Date
    var thema: String = ""
    var geaendert = Date()
    var geloescht = false
}

/// Sitzordnung einer Klasse. Raster 16 × 12, ein Tisch ist 2 × 2 groß.
struct Sitzplan: SyncRecord {
    struct Tisch: Codable, Equatable, Hashable, Identifiable {
        var schueler: UUID
        var x: Double
        var y: Double
        var id: UUID { schueler }
    }
    var id = UUID()
    var klasse: UUID
    var tische: [Tisch] = []
    var geaendert = Date()
    var geloescht = false
}

/// Inhalt der Sync-Datei (vor der Verschlüsselung). Neue Felder in Datensätzen immer als Optional anlegen,
/// neue Listen hier mit decodeIfPresent lesen,
/// damit ältere und neuere App-Versionen dieselbe Datei verwenden können.
struct SyncDocument: Codable, Equatable {
    static let currentFormat = "schulapp-v2"
    /// Stand des Datenformats. Erhöhen, wenn eine ältere App beim Abgleich Daten verlieren würde:
    /// Sie liest die Datei dann nicht mehr und schreibt sie nicht zurück (Versionsprüfung in SyncStore.verarbeite).
    static let aktuelleVersion = 2
    var format = SyncDocument.currentFormat
    var version = SyncDocument.aktuelleVersion
    var klassen: [Klasse] = []
    var hausaufgaben: [Hausaufgabe] = []
    var proben: [Probe] = []
    var planStunden: [PlanStunde] = []
    var termine: [Termin] = []
    var aufgaben: [Aufgabe] = []
    var listen: [Liste] = []
    var lernbereiche: [Lernbereich] = []
    var planungen: [StundenPlanung] = []
    var taetigkeiten: [Taetigkeit] = []
    var noten: [Note] = []
    var nachweise: [Leistungsnachweis] = []
    var belehrungen: [Belehrung] = []
    var belehrungsEintraege: [BelehrungsEintrag] = []
    var schuelerEintraege: [SchuelerEintrag] = []
    var aufsichten: [Aufsicht] = []
    var zeugnisse: [ZeugnisEintrag] = []
    var zeugnisBausteine: [ZeugnisBaustein] = []
    var quali: [QualiEintrag] = []
    var tafeln: [Tafelbild] = []
    var klassenStunden: [KlassenStunde] = []
    var sitzplaene: [Sitzplan] = []
    var papierkorb: [PapierkorbEintrag] = []
    var einstellungen = Einstellungen()

    init() {}

    enum CodingKeys: String, CodingKey { case format, version, klassen, hausaufgaben, proben, planStunden, termine, aufgaben, listen, lernbereiche, planungen, taetigkeiten, noten, nachweise, belehrungen, belehrungsEintraege, schuelerEintraege, aufsichten, zeugnisse, zeugnisBausteine, quali, tafeln, klassenStunden, sitzplaene, papierkorb, einstellungen }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        format = try c.decodeIfPresent(String.self, forKey: .format) ?? SyncDocument.currentFormat
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        klassen = try c.decodeIfPresent([Klasse].self, forKey: .klassen) ?? []
        hausaufgaben = try c.decodeIfPresent([Hausaufgabe].self, forKey: .hausaufgaben) ?? []
        proben = try c.decodeIfPresent([Probe].self, forKey: .proben) ?? []
        planStunden = try c.decodeIfPresent([PlanStunde].self, forKey: .planStunden) ?? []
        termine = try c.decodeIfPresent([Termin].self, forKey: .termine) ?? []
        aufgaben = try c.decodeIfPresent([Aufgabe].self, forKey: .aufgaben) ?? []
        listen = try c.decodeIfPresent([Liste].self, forKey: .listen) ?? []
        lernbereiche = try c.decodeIfPresent([Lernbereich].self, forKey: .lernbereiche) ?? []
        planungen = try c.decodeIfPresent([StundenPlanung].self, forKey: .planungen) ?? []
        taetigkeiten = try c.decodeIfPresent([Taetigkeit].self, forKey: .taetigkeiten) ?? []
        noten = try c.decodeIfPresent([Note].self, forKey: .noten) ?? []
        nachweise = try c.decodeIfPresent([Leistungsnachweis].self, forKey: .nachweise) ?? []
        belehrungen = try c.decodeIfPresent([Belehrung].self, forKey: .belehrungen) ?? []
        belehrungsEintraege = try c.decodeIfPresent([BelehrungsEintrag].self, forKey: .belehrungsEintraege) ?? []
        schuelerEintraege = try c.decodeIfPresent([SchuelerEintrag].self, forKey: .schuelerEintraege) ?? []
        aufsichten = try c.decodeIfPresent([Aufsicht].self, forKey: .aufsichten) ?? []
        zeugnisse = try c.decodeIfPresent([ZeugnisEintrag].self, forKey: .zeugnisse) ?? []
        zeugnisBausteine = try c.decodeIfPresent([ZeugnisBaustein].self, forKey: .zeugnisBausteine) ?? []
        quali = try c.decodeIfPresent([QualiEintrag].self, forKey: .quali) ?? []
        tafeln = try c.decodeIfPresent([Tafelbild].self, forKey: .tafeln) ?? []
        klassenStunden = (try? c.decodeIfPresent([KlassenStunde].self, forKey: .klassenStunden)) ?? []
        sitzplaene = (try? c.decodeIfPresent([Sitzplan].self, forKey: .sitzplaene)) ?? []
        papierkorb = (try? c.decodeIfPresent([PapierkorbEintrag].self, forKey: .papierkorb)) ?? []
        einstellungen = try c.decodeIfPresent(Einstellungen.self, forKey: .einstellungen) ?? Einstellungen()
    }

    /// Führt zwei Stände Eintrag für Eintrag zusammen: Der zuletzt geänderte Eintrag gewinnt.
    static func merge(_ a: SyncDocument, _ b: SyncDocument) -> SyncDocument {
        var m = SyncDocument()
        m.version = max(a.version, b.version, aktuelleVersion)
        m.klassen = mergeRecords(a.klassen, b.klassen)
        m.hausaufgaben = mergeRecords(a.hausaufgaben, b.hausaufgaben)
        m.proben = mergeRecords(a.proben, b.proben)
        m.planStunden = mergeRecords(a.planStunden, b.planStunden)
        m.termine = mergeRecords(a.termine, b.termine)
        m.aufgaben = mergeRecords(a.aufgaben, b.aufgaben)
        m.listen = mergeRecords(a.listen, b.listen)
        m.lernbereiche = mergeRecords(a.lernbereiche, b.lernbereiche)
        m.planungen = mergeRecords(a.planungen, b.planungen)
        m.taetigkeiten = mergeRecords(a.taetigkeiten, b.taetigkeiten)
        m.noten = mergeRecords(a.noten, b.noten)
        m.nachweise = mergeRecords(a.nachweise, b.nachweise)
        m.belehrungen = mergeRecords(a.belehrungen, b.belehrungen)
        m.belehrungsEintraege = mergeRecords(a.belehrungsEintraege, b.belehrungsEintraege)
        m.schuelerEintraege = mergeRecords(a.schuelerEintraege, b.schuelerEintraege)
        m.aufsichten = mergeRecords(a.aufsichten, b.aufsichten)
        m.zeugnisse = mergeRecords(a.zeugnisse, b.zeugnisse)
        m.zeugnisBausteine = mergeRecords(a.zeugnisBausteine, b.zeugnisBausteine)
        m.quali = mergeRecords(a.quali, b.quali)
        m.tafeln = mergeRecords(a.tafeln, b.tafeln)
        m.klassenStunden = mergeRecords(a.klassenStunden, b.klassenStunden)
        m.sitzplaene = mergeRecords(a.sitzplaene, b.sitzplaene)
        m.papierkorb = mergeRecords(a.papierkorb, b.papierkorb)
        m.einstellungen = neuer(b.einstellungen.geaendert, a.einstellungen.geaendert) ? b.einstellungen : a.einstellungen
        return m
    }

    /// Zeitpunkte verlieren beim Speichern als Zahl etwas Genauigkeit. Ohne Spielraum wirkte derselbe Eintrag im
    /// Speicher oft neuer als in der Datei, und die App schrieb bei jedem Abgleich unnötig.
    static func neuer(_ a: Date, _ b: Date) -> Bool { a.timeIntervalSince(b) > 0.00001 }

    static func mergeRecords<T: SyncRecord>(_ a: [T], _ b: [T]) -> [T] {
        var byID: [UUID: T] = [:]
        var order: [UUID] = []
        for r in a + b {
            if let e = byID[r.id] {
                if neuer(r.geaendert, e.geaendert) { byID[r.id] = r }
            } else {
                byID[r.id] = r
                order.append(r.id)
            }
        }
        // Löschvermerke nach 180 Tagen entfernen; bis dahin hat jedes Gerät sie gesehen.
        let grenze = Date().addingTimeInterval(-180 * 24 * 3600)
        return order.compactMap { byID[$0] }.filter { !($0.geloescht && $0.geaendert < grenze) }
    }

    static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .custom { date, enc in
            var c = enc.singleValueContainer()
            try c.encode(date.timeIntervalSince1970)
        }
        e.outputFormatting = [.sortedKeys]
        return e
    }

    static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { dec in
            Date(timeIntervalSince1970: try dec.singleValueContainer().decode(Double.self))
        }
        return d
    }
}

extension SyncDocument {
    /// Leert neue Löschvermerke (gelöscht, aber in `vorher` noch nicht gelöscht bzw. nicht vorhanden),
    /// damit gelöschte Schülerdaten nicht noch 180 Tage lesbar in der Sync-Datei stehen.
    /// `vorher == nil`: alle Löschvermerke leeren (einmalig für ältere Daten), dann mit `versatz`
    /// eine Sekunde später datiert, damit die geleerte Fassung beim Zusammenführen gewinnt.
    mutating func loeschvermerkeLeeren(vorher: SyncDocument?, versatz: TimeInterval = 0) {
        func leeren<T: SyncRecord>(_ neu: inout [T], _ alt: [T]?) {
            guard T.loeschvermerkLeeren, neu.contains(where: \.geloescht) else { return }
            let schon = Set((alt ?? []).filter(\.geloescht).map(\.id))
            for i in neu.indices where neu[i].geloescht && !schon.contains(neu[i].id) {
                var g = neu[i].geleert()
                g.geaendert = neu[i].geaendert.addingTimeInterval(versatz)
                neu[i] = g
            }
        }
        leeren(&klassen, vorher?.klassen)
        leeren(&hausaufgaben, vorher?.hausaufgaben)
        leeren(&proben, vorher?.proben)
        leeren(&planStunden, vorher?.planStunden)
        leeren(&termine, vorher?.termine)
        leeren(&aufgaben, vorher?.aufgaben)
        leeren(&listen, vorher?.listen)
        leeren(&lernbereiche, vorher?.lernbereiche)
        leeren(&planungen, vorher?.planungen)
        leeren(&taetigkeiten, vorher?.taetigkeiten)
        leeren(&noten, vorher?.noten)
        leeren(&nachweise, vorher?.nachweise)
        leeren(&belehrungen, vorher?.belehrungen)
        leeren(&belehrungsEintraege, vorher?.belehrungsEintraege)
        leeren(&schuelerEintraege, vorher?.schuelerEintraege)
        leeren(&aufsichten, vorher?.aufsichten)
        leeren(&zeugnisse, vorher?.zeugnisse)
        leeren(&zeugnisBausteine, vorher?.zeugnisBausteine)
        leeren(&quali, vorher?.quali)
        leeren(&tafeln, vorher?.tafeln)
        leeren(&klassenStunden, vorher?.klassenStunden)
        leeren(&sitzplaene, vorher?.sitzplaene)
        leeren(&papierkorb, vorher?.papierkorb)
    }
}

extension Array where Element: SyncRecord {
    /// Nur nicht gelöschte Einträge.
    var aktiv: [Element] { filter { !$0.geloescht } }
}

/// Fächer der bayerischen Grund- und Mittelschule nach LehrplanPLUS (Auswahl für die Klassen),
/// dazu Förderunterricht, Wochenplan, Klassenrat und Sprechstunde.
enum Faecher {
    /// Im Stundenplan nötig, aber ohne Noten.
    static let ohneNoten: Set<String> = ["Sprechstunde", "Wochenplan", "Förderunterricht"]
    static var mitNoten: [String] { alle.filter { !ohneNoten.contains($0) } }

    /// Fächer, von denen jedes Kind nur eines hat (Religion/Ethik, Wahlpflichtfach, Kunst/Musik).
    struct Wahlgruppe: Identifiable, Hashable {
        let id: String
        let titel: String
        let faecher: [String]
    }

    static let wahlgruppen = [
        Wahlgruppe(id: "religion", titel: "Religion / Ethik",
                   faecher: ["Evangelische Religionslehre", "Katholische Religionslehre", "Ethik",
                             "Orthodoxe Religionslehre", "Islamischer Unterricht"]),
        Wahlgruppe(id: "wahlpflicht", titel: "Wahlpflichtfach",
                   faecher: ["Technik", "Ernährung und Soziales", "Wirtschaft und Kommunikation"]),
        Wahlgruppe(id: "musisch", titel: "Kunst / Musik", faecher: ["Kunst", "Musik"])
    ]

    static func gruppe(von fach: String) -> Wahlgruppe? { wahlgruppen.first { $0.faecher.contains(fach) } }

    /// Kurzform für Listen und Kacheln.
    static func kurz(_ f: String) -> String {
        switch f {
        case "Evangelische Religionslehre": return "ev"
        case "Katholische Religionslehre": return "rk"
        case "Orthodoxe Religionslehre": return "orth"
        case "Islamischer Unterricht": return "IU"
        case "Technik": return "TE"
        case "Ernährung und Soziales": return "ES"
        case "Wirtschaft und Kommunikation": return "WiK"
        case "Kunst": return "Ku"
        case "Musik": return "Mu"
        default: return f
        }
    }

    /// „Deutsch“ bei einem Fach, „ES / TE“ bei mehreren (Kurzformen).
    static func text(_ f: [String]) -> String {
        let f = f.filter { !$0.isEmpty }
        return f.count > 1 ? f.map(kurz).joined(separator: " / ") : (f.first ?? "")
    }

    /// Wählbare Fächer einer Gruppe in einer Klasse: die Gruppenfächer der Klasse, sonst alle.
    static func auswahl(_ g: Wahlgruppe, klassenFaecher: [String]) -> [String] {
        let k = g.faecher.filter { klassenFaecher.contains($0) }
        return k.isEmpty ? g.faecher : k
    }

    /// Sortiert nach der Liste oben.
    static func sortiert(_ f: [String]) -> [String] {
        f.sorted { (alle.firstIndex(of: $0) ?? 999, $0) < (alle.firstIndex(of: $1) ?? 999, $1) }
    }

    static let alle = [
        "Deutsch", "Mathematik", "Englisch",
        // Grundschule
        "Heimat- und Sachunterricht", "Werken und Gestalten",
        // Mittelschule
        "Geschichte/Politik/Geographie", "Natur und Technik",
        "Wirtschaft und Beruf", "Technik", "Wirtschaft und Kommunikation", "Ernährung und Soziales",
        // beide Schularten
        "Katholische Religionslehre", "Evangelische Religionslehre", "Orthodoxe Religionslehre",
        "Islamischer Unterricht", "Ethik",
        "Sport", "Musik", "Kunst", "Informatik", "Deutsch als Zweitsprache",
        // zusätzlich
        "Förderunterricht", "Wochenplan", "Klassenrat", "Sprechstunde"
    ]
}
