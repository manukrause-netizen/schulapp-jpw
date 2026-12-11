import Foundation

/// Jeder Datensatz, der über die Sync-Datei abgeglichen wird.
/// Gelöschte Einträge bleiben als Löschvermerk erhalten, damit das Löschen auf allen Geräten ankommt.
protocol SyncRecord: Codable, Identifiable, Equatable where ID == UUID {
    var id: UUID { get }
    var geaendert: Date { get set }
    var geloescht: Bool { get set }
}

struct Klasse: SyncRecord {
    var id = UUID()
    var name: String
    var faecher: [String] = []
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
    var geaendert = Date()
    var geloescht = false
}

/// Eigener Termin im Kalender.
struct Termin: SyncRecord {
    var id = UUID()
    var titel: String
    var datum: Date
    var uhrzeit: Date?
    var notiz: String = ""
    var geaendert = Date()
    var geloescht = false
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
    var kalenderAbo: String?
    var geaendert = Date(timeIntervalSince1970: 0)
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

/// Inhalt der Sync-Datei (vor der Verschlüsselung). Neue Felder in Datensätzen immer als Optional anlegen,
/// neue Listen hier mit decodeIfPresent lesen,
/// damit ältere und neuere App-Versionen dieselbe Datei verwenden können.
struct SyncDocument: Codable, Equatable {
    static let currentFormat = "schulapp-v2"
    var format = SyncDocument.currentFormat
    var version = 1
    var klassen: [Klasse] = []
    var hausaufgaben: [Hausaufgabe] = []
    var proben: [Probe] = []
    var planStunden: [PlanStunde] = []
    var termine: [Termin] = []
    var aufgaben: [Aufgabe] = []
    var einstellungen = Einstellungen()

    init() {}

    enum CodingKeys: String, CodingKey { case format, version, klassen, hausaufgaben, proben, planStunden, termine, aufgaben, einstellungen }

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
        einstellungen = try c.decodeIfPresent(Einstellungen.self, forKey: .einstellungen) ?? Einstellungen()
    }

    /// Führt zwei Stände Eintrag für Eintrag zusammen: Der zuletzt geänderte Eintrag gewinnt.
    static func merge(_ a: SyncDocument, _ b: SyncDocument) -> SyncDocument {
        var m = SyncDocument()
        m.version = max(a.version, b.version)
        m.klassen = mergeRecords(a.klassen, b.klassen)
        m.hausaufgaben = mergeRecords(a.hausaufgaben, b.hausaufgaben)
        m.proben = mergeRecords(a.proben, b.proben)
        m.planStunden = mergeRecords(a.planStunden, b.planStunden)
        m.termine = mergeRecords(a.termine, b.termine)
        m.aufgaben = mergeRecords(a.aufgaben, b.aufgaben)
        m.einstellungen = b.einstellungen.geaendert > a.einstellungen.geaendert ? b.einstellungen : a.einstellungen
        return m
    }

    static func mergeRecords<T: SyncRecord>(_ a: [T], _ b: [T]) -> [T] {
        var byID: [UUID: T] = [:]
        var order: [UUID] = []
        for r in a + b {
            if let e = byID[r.id] {
                if r.geaendert > e.geaendert { byID[r.id] = r }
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

extension Array where Element: SyncRecord {
    /// Nur nicht gelöschte Einträge.
    var aktiv: [Element] { filter { !$0.geloescht } }
}

/// Fächer der Mittelschule nach LehrplanPLUS Bayern (Auswahl für die Klassen).
enum Faecher {
    static let alle = [
        "Deutsch", "Mathematik", "Englisch",
        "Geschichte/Politik/Geographie", "Natur und Technik",
        "Wirtschaft und Beruf", "Technik", "Wirtschaft und Kommunikation", "Ernährung und Soziales",
        "Katholische Religionslehre", "Evangelische Religionslehre", "Ethik",
        "Sport", "Musik", "Kunst", "Deutsch als Zweitsprache"
    ]
}
