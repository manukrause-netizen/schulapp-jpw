import Foundation
import SwiftUI

/// Eigene Hausaufgabe, die das Kind selbst einträgt.
struct EigeneHausaufgabe: Codable, Identifiable, Equatable {
    var id = UUID()
    var fach: String
    var text: String
    var faellig: Date
    var erledigt = false
}

/// Eigener Probentermin (z. B. angesagter Test, den die Lehrkraft noch nicht eingetragen hat).
struct EigeneProbe: Codable, Identifiable, Equatable {
    var id = UUID()
    var fach: String
    var thema: String
    var datum: Date
}

/// Eintrag der To-do-Liste.
struct ToDo: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var datum: Date?
    var erledigt = false
    var erstellt = Date()
}

/// Alles, was die App auf dem Gerät speichert. Keine Konten, keine Passwörter:
/// die ByCS-Anmeldung liegt nur im Browser-Speicher der App (wie in Safari).
struct HeftDaten: Codable, Equatable {
    /// Zuletzt geladene Dateien der Lehrkräfte (Dateiname → Inhalt), damit die App offline läuft.
    var feeds: [String: Klassenfeed] = [:]
    /// Klasse laut Space-Name, z. B. „7a“.
    var klasse: String?
    var letzterAbruf: Date?
    /// IDs erledigter Hausaufgaben der Lehrkräfte.
    var erledigt: Set<String> = []
    var eigeneHA: [EigeneHausaufgabe] = []
    var eigeneProben: [EigeneProbe] = []
    var todos: [ToDo] = []
    /// Proben-ID → Lernschritte.
    var lernplaene: [String: [LernSchritt]] = [:]
    var tasche = TaschenStand()
    /// Dinge, die jeden Tag in die Tasche gehören.
    var taschenDinge = ["Mäppchen", "Hausaufgaben", "Trinkflasche"]

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        feeds = (try? c.decodeIfPresent([String: Klassenfeed].self, forKey: .feeds)) ?? [:]
        klasse = try? c.decodeIfPresent(String.self, forKey: .klasse)
        letzterAbruf = try? c.decodeIfPresent(Date.self, forKey: .letzterAbruf)
        erledigt = (try? c.decodeIfPresent(Set<String>.self, forKey: .erledigt)) ?? []
        eigeneHA = (try? c.decodeIfPresent([EigeneHausaufgabe].self, forKey: .eigeneHA)) ?? []
        eigeneProben = (try? c.decodeIfPresent([EigeneProbe].self, forKey: .eigeneProben)) ?? []
        todos = (try? c.decodeIfPresent([ToDo].self, forKey: .todos)) ?? []
        lernplaene = (try? c.decodeIfPresent([String: [LernSchritt]].self, forKey: .lernplaene)) ?? [:]
        tasche = (try? c.decodeIfPresent(TaschenStand.self, forKey: .tasche)) ?? TaschenStand()
        taschenDinge = (try? c.decodeIfPresent([String].self, forKey: .taschenDinge)) ?? HeftDaten().taschenDinge
    }
}

/// Eine Zeile der Hausaufgabenliste (von der Lehrkraft oder eigene).
struct HAZeile: Identifiable, Equatable {
    let id: String
    let fach: String
    let text: String
    let hinweis: String
    let faellig: Date
    let eigen: Bool
    let lehrkraft: String
    var erledigt: Bool
}

struct ProbenZeile: Identifiable, Equatable {
    let id: String
    let fach: String
    let thema: String
    let hinweis: String
    let datum: Date
    let eigen: Bool
}

@MainActor
final class Heft: ObservableObject {
    @Published var daten = HeftDaten() { didSet { if daten != oldValue { speichern() } } }

    private static var datei: URL {
        let ordner = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        return ordner.appendingPathComponent("Hausaufgabenheft.json")
    }

    init() {
        if let d = try? Data(contentsOf: Self.datei), let h = try? JSONDecoder().decode(HeftDaten.self, from: d) {
            daten = h
        }
    }

    private func speichern() {
        guard let d = try? JSONEncoder().encode(daten) else { return }
        try? d.write(to: Self.datei, options: [.atomic, .completeFileProtection])
    }

    // MARK: Hausaufgaben

    /// Alle Hausaufgaben (Lehrkräfte + eigene), gleiche Einträge mehrerer Lehrkräfte nur einmal.
    var hausaufgaben: [HAZeile] {
        var gesehen = Set<String>()
        var z: [HAZeile] = []
        for (_, f) in daten.feeds.sorted(by: { $0.key < $1.key }) {
            for h in f.hausaufgaben {
                guard let d = Tag.lesen(h.faellig) else { continue }
                let schluessel = [h.fach, h.aufgabe, h.faellig].joined(separator: "|").lowercased()
                guard gesehen.insert(schluessel).inserted else { continue }
                z.append(HAZeile(id: h.id, fach: h.fach, text: h.aufgabe, hinweis: h.hinweis ?? "", faellig: d,
                                 eigen: false, lehrkraft: f.lehrkraft ?? "", erledigt: daten.erledigt.contains(h.id)))
            }
        }
        for h in daten.eigeneHA {
            z.append(HAZeile(id: h.id.uuidString, fach: h.fach, text: h.text, hinweis: "", faellig: Tag.start(h.faellig),
                             eigen: true, lehrkraft: "", erledigt: h.erledigt))
        }
        return z.sorted { ($0.faellig, Faecher.rang($0.fach), $0.text) < ($1.faellig, Faecher.rang($1.fach), $1.text) }
    }

    /// Offene Hausaufgaben ab heute.
    var offeneHA: [HAZeile] {
        let heute = Tag.start(Date())
        return hausaufgaben.filter { !$0.erledigt && $0.faellig >= heute }
    }

    func umschalten(_ z: HAZeile) {
        if z.eigen {
            if let i = daten.eigeneHA.firstIndex(where: { $0.id.uuidString == z.id }) { daten.eigeneHA[i].erledigt.toggle() }
        } else if daten.erledigt.contains(z.id) {
            daten.erledigt.remove(z.id)
        } else {
            daten.erledigt.insert(z.id)
        }
    }

    func eigeneHA(_ z: HAZeile) -> EigeneHausaufgabe? { daten.eigeneHA.first { $0.id.uuidString == z.id } }

    func speichere(_ h: EigeneHausaufgabe) {
        if let i = daten.eigeneHA.firstIndex(where: { $0.id == h.id }) { daten.eigeneHA[i] = h } else { daten.eigeneHA.append(h) }
    }

    func loescheHA(_ id: UUID) { daten.eigeneHA.removeAll { $0.id == id } }

    // MARK: Proben

    var proben: [ProbenZeile] {
        var gesehen = Set<String>()
        var z: [ProbenZeile] = []
        for (_, f) in daten.feeds.sorted(by: { $0.key < $1.key }) {
            for p in f.proben {
                guard let d = Tag.lesen(p.datum) else { continue }
                let schluessel = [p.fach, p.datum].joined(separator: "|").lowercased()
                guard gesehen.insert(schluessel).inserted else { continue }
                z.append(ProbenZeile(id: p.id, fach: p.fach, thema: p.thema, hinweis: p.hinweis ?? "", datum: d, eigen: false))
            }
        }
        for p in daten.eigeneProben {
            z.append(ProbenZeile(id: p.id.uuidString, fach: p.fach, thema: p.thema, hinweis: "", datum: Tag.start(p.datum), eigen: true))
        }
        return z.sorted { ($0.datum, Faecher.rang($0.fach)) < ($1.datum, Faecher.rang($1.fach)) }
    }

    var kommendeProben: [ProbenZeile] {
        let heute = Tag.start(Date())
        return proben.filter { $0.datum >= heute }
    }

    func eigeneProbe(_ z: ProbenZeile) -> EigeneProbe? { daten.eigeneProben.first { $0.id.uuidString == z.id } }

    func speichere(_ p: EigeneProbe) {
        if let i = daten.eigeneProben.firstIndex(where: { $0.id == p.id }) { daten.eigeneProben[i] = p } else { daten.eigeneProben.append(p) }
    }

    func loescheProbe(_ id: UUID) { daten.eigeneProben.removeAll { $0.id == id } }

    // MARK: To-dos

    func speichere(_ t: ToDo) {
        if let i = daten.todos.firstIndex(where: { $0.id == t.id }) { daten.todos[i] = t } else { daten.todos.append(t) }
    }

    func loescheToDo(_ id: UUID) { daten.todos.removeAll { $0.id == id } }

    var offeneToDos: [ToDo] {
        daten.todos.filter { !$0.erledigt }.sorted {
            ($0.datum ?? .distantFuture, $0.erstellt) < ($1.datum ?? .distantFuture, $1.erstellt)
        }
    }

    // MARK: Abruf

    /// Übernimmt die Dateien aus dem Klassen-Space. Alte Häkchen von Aufgaben, die es nicht mehr gibt, fallen weg.
    func uebernehmen(_ feeds: [String: Klassenfeed], klasse: String?) {
        var d = daten
        d.feeds = feeds
        d.klasse = klasse ?? d.klasse
        d.letzterAbruf = Date()
        let ids = Set(feeds.values.flatMap { $0.hausaufgaben.map(\.id) })
        d.erledigt = d.erledigt.intersection(ids)
        // Eigene Einträge, die länger als 4 Wochen vorbei sind, aufräumen.
        let grenze = Tag.plus(Date(), -28)
        d.eigeneHA.removeAll { $0.faellig < grenze }
        d.eigeneProben.removeAll { $0.datum < grenze }
        d.todos.removeAll { $0.erledigt && ($0.datum ?? $0.erstellt) < grenze }
        daten = d
        // Lernpläne vergangener oder gestrichener Proben fallen weg.
        let probenIDs = Set(proben.filter { $0.datum >= grenze }.map(\.id))
        if !feeds.isEmpty { daten.lernplaene = daten.lernplaene.filter { probenIDs.contains($0.key) } }
    }

    /// Neue Hausaufgaben seit dem letzten Abruf (für den Hinweis „2 neue Hausaufgaben“).
    func neueHA(in feeds: [String: Klassenfeed]) -> Int {
        let alt = Set(daten.feeds.values.flatMap { $0.hausaufgaben.map(\.id) })
        let heute = Tag.iso(Date())
        return Set(feeds.values.flatMap { $0.hausaufgaben.filter { $0.faellig >= heute }.map(\.id) }).subtracting(alt).count
    }
}

/// Fächer der Mittelschule (LehrplanPLUS) mit Farbe und Kurzform.
enum Faecher {
    static let alle = [
        "Deutsch", "Mathematik", "Englisch", "Geschichte/Politik/Geographie", "Natur und Technik",
        "Wirtschaft und Beruf", "Technik", "Wirtschaft und Kommunikation", "Ernährung und Soziales",
        "Informatik", "Katholische Religionslehre", "Evangelische Religionslehre", "Islamischer Unterricht", "Ethik",
        "Sport", "Musik", "Kunst", "Deutsch als Zweitsprache", "Wochenplan", "Sonstiges"
    ]

    static func rang(_ f: String) -> Int { alle.firstIndex(of: f) ?? 99 }

    static func kurz(_ f: String) -> String {
        switch f {
        case "Deutsch": return "D"
        case "Mathematik": return "M"
        case "Englisch": return "E"
        case "Geschichte/Politik/Geographie": return "GPG"
        case "Natur und Technik": return "NT"
        case "Wirtschaft und Beruf": return "WiB"
        case "Technik": return "TE"
        case "Wirtschaft und Kommunikation": return "WiK"
        case "Ernährung und Soziales": return "ES"
        case "Informatik": return "Inf"
        case "Katholische Religionslehre": return "rk"
        case "Evangelische Religionslehre": return "ev"
        case "Islamischer Unterricht": return "IU"
        case "Ethik": return "Eth"
        case "Sport": return "Sp"
        case "Musik": return "Mu"
        case "Kunst": return "Ku"
        case "Deutsch als Zweitsprache": return "DaZ"
        case "Wochenplan": return "WP"
        default: return String(f.prefix(3))
        }
    }

    static func farbe(_ f: String) -> Color {
        switch f {
        case "Deutsch": return Palette.terrakotta
        case "Mathematik": return Palette.blau
        case "Englisch": return Palette.flieder
        case "Geschichte/Politik/Geographie": return Palette.ocker
        case "Natur und Technik": return Palette.salbei
        case "Wirtschaft und Beruf", "Wirtschaft und Kommunikation": return Palette.petrol
        case "Technik", "Informatik": return Palette.graublau
        case "Ernährung und Soziales": return Palette.kupfer
        case "Katholische Religionslehre", "Evangelische Religionslehre", "Islamischer Unterricht", "Ethik":
            return Palette.braun
        case "Sport": return Palette.gruen
        case "Musik", "Kunst": return Palette.altrosa
        default: return .accentColor
        }
    }
}
