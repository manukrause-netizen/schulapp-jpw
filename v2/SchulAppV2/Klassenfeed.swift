import Foundation

/// Datei, die jede Lehrkraft in den Klassen-Space „Hausaufgaben <Klasse>“ im ByCS-Drive legt.
/// Gleiche Datei in Lehrer-App (v2/SchulAppV2/Klassenfeed.swift) und Schüler-App
/// (v2-schueler/Hausaufgabenheft/Klassenfeed.swift): bei Änderungen beide anpassen.
/// Enthält keine Schülerdaten, nur Fach, Aufgabe, Fälligkeit und Probentermine der Klasse.
/// Felder wie im Klassen-Feed von sync.php (Version 1), damit beide Wege dieselben Daten tragen.
struct Klassenfeed: Codable, Equatable {
    static let typWert = "SchulApp-JPW-Klassenfeed"
    /// Name der Klassen-Spaces im ByCS-Drive: „Hausaufgaben 7a“.
    static let spacePraefix = "Hausaufgaben "
    static let dateiEndung = ".json"

    struct Hausaufgabe: Codable, Equatable, Hashable, Identifiable {
        var id: String
        var fach: String
        var aufgabe: String
        var hinweis: String?
        /// „2026-12-15“
        var gestellt: String?
        var faellig: String
    }

    struct Probe: Codable, Equatable, Hashable, Identifiable {
        var id: String
        var fach: String
        var thema: String
        var hinweis: String?
        var datum: String
    }

    /// Stundenplan der Klasse (Klassenstundenplan aus dem Modul Unterricht des Lehrerpults).
    /// Nur in der Datei der Lehrkraft, die ihn pflegt. Liegen mehrere vor, gilt der mit dem neuesten `stand`.
    struct Stundenplan: Codable, Equatable {
        struct Stunde: Codable, Equatable, Hashable {
            /// Mo = 1 … Fr = 5
            var tag: Int
            /// 0 = 1. Stunde
            var stunde: Int
            var fach: String
            /// Parallele Fächer, z. B. Religion/Ethik oder Wahlpflichtfach.
            var weitereFaecher: [String]?
            var lehrkraft: String?
            var raum: String?

            var alleFaecher: [String] { [fach] + (weitereFaecher ?? []) }
        }

        /// Beginn/Ende in Minuten seit Mitternacht; `name` nur bei Pausen.
        struct Zeit: Codable, Equatable, Hashable {
            var beginn: Int
            var ende: Int
            var name: String?
        }

        /// ISO-8601-Zeitpunkt der letzten Änderung am Plan.
        var stand: String
        /// Unterrichtsstunden (Index = Stunde).
        var zeiten: [Zeit]
        var pausen: [Zeit]?
        var stunden: [Stunde]

        var standDatum: Date? { ISO8601DateFormatter().date(from: stand) }
    }

    var typ = Klassenfeed.typWert
    var version = 2
    var klasse: String
    /// Name, wie ihn die Lehrkraft eingetragen hat (z. B. „Hr. Krause“); optional.
    var lehrkraft: String?
    /// Name der Schule aus den Einstellungen der Lehrer-App (Lehrerpult → Schule); optional.
    var schule: String?
    /// ISO-8601-Zeitpunkt der letzten Änderung.
    var stand: String
    var hausaufgaben: [Hausaufgabe]
    var proben: [Probe]
    /// Klassenstundenplan; ältere Dateien und Lehrkräfte ohne Plan: nil.
    var stundenplan: Stundenplan?

    enum CodingKeys: String, CodingKey { case typ, version, klasse, lehrkraft, schule, stand, hausaufgaben, proben, stundenplan }

    init(klasse: String, lehrkraft: String?, schule: String? = nil, stand: Date, hausaufgaben: [Hausaufgabe], proben: [Probe],
         stundenplan: Stundenplan? = nil) {
        self.klasse = klasse
        self.lehrkraft = lehrkraft
        self.schule = schule
        self.stand = ISO8601DateFormatter().string(from: stand)
        self.hausaufgaben = hausaufgaben
        self.proben = proben
        self.stundenplan = stundenplan
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        typ = try c.decodeIfPresent(String.self, forKey: .typ) ?? ""
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        klasse = try c.decodeIfPresent(String.self, forKey: .klasse) ?? ""
        lehrkraft = try c.decodeIfPresent(String.self, forKey: .lehrkraft)
        schule = try? c.decodeIfPresent(String.self, forKey: .schule)
        stand = try c.decodeIfPresent(String.self, forKey: .stand) ?? ""
        hausaufgaben = (try? c.decodeIfPresent([Hausaufgabe].self, forKey: .hausaufgaben)) ?? []
        proben = (try? c.decodeIfPresent([Probe].self, forKey: .proben)) ?? []
        stundenplan = try? c.decodeIfPresent(Stundenplan.self, forKey: .stundenplan)
    }

    var standDatum: Date? { ISO8601DateFormatter().date(from: stand) }

    /// Klassenname aus dem Space-Namen („Hausaufgaben 7a“ → „7a“), sonst nil.
    static func klasse(ausSpace name: String) -> String? {
        guard name.hasPrefix(spacePraefix) else { return nil }
        let k = name.dropFirst(spacePraefix.count).trimmingCharacters(in: .whitespaces)
        return k.isEmpty ? nil : k
    }

    static func lesen(_ daten: Data) -> Klassenfeed? {
        guard let f = try? JSONDecoder().decode(Klassenfeed.self, from: daten), f.typ == typWert else { return nil }
        return f
    }

    func daten() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try e.encode(self)
    }
}
