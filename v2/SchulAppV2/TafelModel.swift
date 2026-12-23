import SwiftUI

// MARK: - Datenmodell Tafel (wie das Whiteboard der Version 1)

/// Ein Tafelbild: Bausteine (Uhr, Timer, Text …) und eine Zeichnung, Fläche 1280 × 720 Punkte.
struct Tafelbild: SyncRecord {
    static let breite: Double = 1280
    static let hoehe: Double = 720

    var id = UUID()
    var name: String
    /// nil = für alle Klassen, sonst nur für diese Klasse.
    var klasse: UUID? = nil
    var bausteine: [TafelBaustein] = []
    var striche: [TafelStrich] = []
    var erstellt = Date()
    var geaendert = Date()
    var geloescht = false

    /// Gleicher Inhalt ohne Rücksicht auf das Änderungsdatum.
    func gleicherInhalt(_ b: Tafelbild) -> Bool {
        name == b.name && klasse == b.klasse && bausteine == b.bausteine && striche == b.striche && geloescht == b.geloescht
    }

    /// Freien Platz für einen neuen Baustein suchen (wie in V1).
    func freierPlatz(w: Double, h: Double) -> CGPoint {
        func trifft(_ x: Double, _ y: Double) -> Bool {
            bausteine.contains { x < $0.x + $0.w + 16 && x + w + 16 > $0.x && y < $0.y + $0.h + 44 && y + h + 44 > $0.y }
        }
        var y = 40.0
        while y <= Tafelbild.hoehe - h {
            var x = 20.0
            while x <= Tafelbild.breite - w {
                if !trifft(x, y) { return CGPoint(x: x, y: y) }
                x += 20
            }
            y += 20
        }
        let n = Double(bausteine.count % 8)
        return CGPoint(x: min(Tafelbild.breite - w, 40 + n * 30), y: min(Tafelbild.hoehe - h, 40 + n * 30))
    }
}

/// Ein Strich der Zeichnung in Tafel-Koordinaten.
struct TafelStrich: Codable, Equatable, Hashable {
    var farbe: String
    var breite: Double
    var radierer: Bool? = nil
    /// x0, y0, x1, y1, … (auf eine Nachkommastelle gerundet, damit die Sync-Datei klein bleibt)
    var punkte: [Double] = []

    var punktListe: [CGPoint] {
        stride(from: 0, to: punkte.count - 1, by: 2).map { CGPoint(x: punkte[$0], y: punkte[$0 + 1]) }
    }
}

struct TafelTeam: Codable, Equatable, Hashable {
    var name: String
    var punkte: Int
}

enum BausteinTyp: String, Codable, CaseIterable, Identifiable {
    case uhr, countdown, text, bild, qr, heute, phase, ampel, punkte, timer, wuerfel, gluecksrad,
         kopfrechnen, klang, ziel, dienste, stimmung, abstimmung, geraeusch, fertig, gruppen, notiz

    var id: String { rawValue }

    /// Unbekannte Typen (neuere App-Version) werden als Notizzettel gelesen.
    init(from d: Decoder) throws {
        self = BausteinTyp(rawValue: try d.singleValueContainer().decode(String.self)) ?? .notiz
    }

    var name: String {
        switch self {
        case .uhr: return "Uhr"
        case .countdown: return "Countdown"
        case .text: return "Text / Aufgabe"
        case .bild: return "Bild"
        case .qr: return "QR-Code"
        case .heute: return "Heute vorzulegen"
        case .phase: return "Arbeitsphase"
        case .ampel: return "Ampel"
        case .punkte: return "Punktestand"
        case .timer: return "Timer"
        case .wuerfel: return "Würfel"
        case .gluecksrad: return "Glücksrad"
        case .kopfrechnen: return "Kopfrechnen"
        case .klang: return "Klangkulisse"
        case .ziel: return "Klassenziel"
        case .dienste: return "Dienste"
        case .stimmung: return "Stimmung"
        case .abstimmung: return "Abstimmung"
        case .geraeusch: return "Geräuschbudget"
        case .fertig: return "Wer ist fertig?"
        case .gruppen: return "Gruppen"
        case .notiz: return "Notizzettel"
        }
    }

    var symbol: String {
        switch self {
        case .uhr: return "clock"
        case .countdown: return "hourglass"
        case .text: return "textformat"
        case .bild: return "photo"
        case .qr: return "qrcode"
        case .heute: return "checkmark.circle"
        case .phase: return "person.2"
        case .ampel: return "light.beacon.max"
        case .punkte: return "trophy"
        case .timer: return "timer"
        case .wuerfel: return "die.face.5"
        case .gluecksrad: return "circle.circle"
        case .kopfrechnen: return "plus.forwardslash.minus"
        case .klang: return "waveform"
        case .ziel: return "target"
        case .dienste: return "list.bullet"
        case .stimmung: return "face.smiling"
        case .abstimmung: return "chart.bar.xaxis"
        case .geraeusch: return "speaker.wave.2"
        case .fertig: return "checkmark.square"
        case .gruppen: return "person.3"
        case .notiz: return "note.text"
        }
    }

    var groesse: CGSize {
        switch self {
        case .uhr: return CGSize(width: 240, height: 120)
        case .countdown: return CGSize(width: 620, height: 260)
        case .text: return CGSize(width: 420, height: 220)
        case .bild: return CGSize(width: 360, height: 260)
        case .qr: return CGSize(width: 300, height: 340)
        case .heute: return CGSize(width: 620, height: 220)
        case .phase: return CGSize(width: 360, height: 220)
        case .ampel: return CGSize(width: 150, height: 330)
        case .punkte: return CGSize(width: 440, height: 240)
        case .timer: return CGSize(width: 320, height: 300)
        case .wuerfel: return CGSize(width: 320, height: 220)
        case .gluecksrad: return CGSize(width: 380, height: 420)
        case .kopfrechnen: return CGSize(width: 440, height: 260)
        case .klang: return CGSize(width: 340, height: 220)
        case .ziel: return CGSize(width: 520, height: 220)
        case .dienste: return CGSize(width: 400, height: 280)
        case .stimmung: return CGSize(width: 460, height: 200)
        case .abstimmung: return CGSize(width: 560, height: 380)
        case .geraeusch: return CGSize(width: 420, height: 220)
        case .fertig: return CGSize(width: 520, height: 280)
        case .gruppen: return CGSize(width: 560, height: 300)
        case .notiz: return CGSize(width: 280, height: 240)
        }
    }
}

/// Ein Baustein auf der Tafel. Welche Felder benutzt werden, hängt vom Typ ab (alle optional).
struct TafelBaustein: Codable, Equatable, Identifiable {
    var id = UUID()
    var typ: BausteinTyp
    var x: Double
    var y: Double
    var w: Double
    var h: Double
    /// Countdown-Titel, Text, Notiz, Klassenziel, Frage der Abstimmung
    var text: String? = nil
    /// Schriftgröße als Anteil der Höhe (Text)
    var schrift: Double? = nil
    /// Countdown „bis“ (HH:mm)
    var uhrzeit: String? = nil
    /// QR-Code
    var link: String? = nil
    /// Heute vorzulegen: Schultage vor/zurück; Dienste: Wochen weitergerückt
    var versatz: Int? = nil
    /// Arbeitsphase (EA, PA, …), Ampel (r, y, g), Kopfrechnen-Stufe, Klangart, Vorlage der Abstimmung (nil = noch keine gewählt)
    var wahl: String? = nil
    /// Timer
    var minuten: Int? = nil
    /// Würfel (1/2), Ziel (Sterne gesamt), Gruppengröße
    var anzahl: Int? = nil
    /// Ziel (erreichte Sterne), Geräuschbudget (0–100)
    var stand: Int? = nil
    var teams: [TafelTeam]? = nil
    /// Stimmung: Stimmen je Gesicht; Abstimmung: Stimmen je Antwort
    var zaehler: [Int]? = nil
    /// Dienste: Namen der Dienste; Wer ist fertig?: Schüler-IDs; Abstimmung: Antworten
    var liste: [String]? = nil
    /// Gruppen: Schüler-IDs je Gruppe
    var gruppen: [[String]]? = nil
    /// Notizzettel (Hex)
    var farbe: String? = nil
    /// Bild (JPEG, höchstens 1200 px)
    var bild: Data? = nil
    /// Glücksrad: Gezogene entfernen; Abstimmung: Ergebnis verdeckt
    var an: Bool? = nil
    var lautstaerke: Double? = nil

    static func neu(_ typ: BausteinTyp, bei p: CGPoint) -> TafelBaustein {
        let g = typ.groesse
        var b = TafelBaustein(typ: typ, x: p.x, y: p.y, w: g.width, h: g.height)
        switch typ {
        case .countdown: b.text = "Wochenplan"; b.uhrzeit = "08:45"
        case .text: b.text = "Aufgabe"; b.schrift = 0.18
        case .heute: b.versatz = 0
        case .phase: b.wahl = "EA"
        case .ampel: b.wahl = "g"
        case .punkte: b.teams = [TafelTeam(name: "Team A", punkte: 0), TafelTeam(name: "Team B", punkte: 0)]
        case .timer: b.minuten = 5
        case .wuerfel: b.anzahl = 2
        case .gluecksrad: b.an = false
        case .kopfrechnen: b.wahl = "1x1"
        case .klang: b.wahl = "brown"; b.lautstaerke = 0.3
        case .ziel: b.text = "Pünktlich nach der Pause im Zimmer"; b.anzahl = 10; b.stand = 3
        case .dienste: b.liste = ["Tafel", "Ordnung", "Austeilen", "Fenster und Licht"]; b.versatz = 0
        case .stimmung: b.zaehler = [0, 0, 0, 0, 0]
        case .abstimmung: b.an = false
        case .geraeusch: b.stand = 100
        case .fertig: b.liste = []
        case .gruppen: b.anzahl = 3; b.gruppen = []
        case .notiz: b.text = "Notiz"; b.farbe = "#FFE58F"
        case .uhr, .bild, .qr: break
        }
        return b
    }
}

// MARK: - Hilfen

enum TafelFarbe {
    static let stifte = ["#1C1C1E", "#B25A5F", "#3D7D69", "#007AFF", "#FF9500"]
    static let notizen = ["#FFE58F", "#B7EB8F", "#91D5FF", "#FFADD2", "#FFD8BF"]

    static func color(_ hex: String?) -> Color {
        var s = (hex ?? "").trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return .yellow }
        return Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

/// Arbeitsphasen wie in V1.
enum TafelPhase: String, CaseIterable {
    case EA, PA, GA, PL, ST
    var name: String {
        switch self {
        case .EA: return "Einzelarbeit"
        case .PA: return "Partnerarbeit"
        case .GA: return "Gruppenarbeit"
        case .PL: return "Plenum"
        case .ST: return "Stillarbeit"
        }
    }
    var personen: Int {
        switch self {
        case .EA: return 1
        case .PA: return 2
        case .GA: return 4
        case .PL: return 6
        case .ST: return 0
        }
    }
}

/// Vorlagen für den Baustein „Abstimmung“. Frage und Antworten lassen sich danach frei ändern.
struct AbstimmungsVorlage: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let frage: String
    let antworten: [String]

    static let hoechstens = 8

    static let alle: [AbstimmungsVorlage] = [
        .init(id: "janein", name: "Ja / Nein", symbol: "hand.thumbsup", frage: "Bist du dafür?",
              antworten: ["👍 Ja", "👎 Nein"]),
        .init(id: "enthaltung", name: "Mit Enthaltung", symbol: "hand.raised", frage: "Bist du dafür?",
              antworten: ["👍 Dafür", "👎 Dagegen", "✋ Enthaltung"]),
        .init(id: "verstanden", name: "Verstanden?", symbol: "lightbulb", frage: "Hast du es verstanden?",
              antworten: ["🟢 Alles klar", "🟡 Zum Teil", "🔴 Noch nicht"]),
        .init(id: "quiz", name: "Quiz A bis D", symbol: "questionmark.circle", frage: "Welche Antwort stimmt?",
              antworten: ["A", "B", "C", "D"]),
        .init(id: "schwierig", name: "Schwierigkeit", symbol: "gauge.with.dots.needle.50percent", frage: "Wie schwierig war die Aufgabe?",
              antworten: ["Leicht", "Genau richtig", "Schwierig", "Zu schwierig"]),
        .init(id: "meinung", name: "Meinung", symbol: "quote.bubble", frage: "Wie sehr stimmst du zu?",
              antworten: ["Stimme voll zu", "Stimme eher zu", "Stimme eher nicht zu", "Stimme nicht zu"]),
        .init(id: "skala", name: "Skala 1 bis 5", symbol: "chart.bar", frage: "Wie hat dir die Stunde gefallen?",
              antworten: ["5 · sehr gut", "4", "3", "2", "1 · gar nicht"]),
        .init(id: "eigene", name: "Eigene Frage", symbol: "square.and.pencil", frage: "Unsere Frage",
              antworten: ["Antwort 1", "Antwort 2", "Antwort 3"])
    ]
}

/// Kopfrechenaufgaben wie in V1 (Jgst. 5–9).
enum Kopfrechnen {
    static let stufen: [(String, String)] = [("1x1", "1×1"), ("plus", "+ −"), ("div", ":"), ("dez", "Dezimal"), ("proz", "%")]

    static func aufgabe(_ stufe: String) -> (String, String) {
        func r(_ a: Int, _ b: Int) -> Int { Int.random(in: a...b) }
        switch stufe {
        case "1x1":
            let a = r(2, 10), b = r(2, 10); return ("\(a) · \(b)", "\(a * b)")
        case "plus":
            let a = r(12, 99), b = r(12, 99)
            return Bool.random() ? ("\(a) + \(b)", "\(a + b)") : ("\(max(a, b)) − \(min(a, b))", "\(abs(a - b))")
        case "div":
            let b = r(2, 12), q = r(2, 12); return ("\(b * q) : \(b)", "\(q)")
        case "proz":
            let p = [10, 20, 25, 50, 75][r(0, 4)], g = r(2, 20) * 20
            return ("\(p) % von \(g)", zahl(Double(g * p) / 100))
        default:
            let a = Double(r(2, 9)) / 10, b = r(2, 9)
            return ("\(zahl(a)) · \(b)", zahl((a * Double(b) * 10).rounded() / 10))
        }
    }

    static func zahl(_ d: Double) -> String {
        d == d.rounded() ? String(Int(d)) : String(format: "%g", d).replacingOccurrences(of: ".", with: ",")
    }
}

// MARK: - Tafelbild-Datei (Export/Import)

enum TafelDatei {
    static let typ = "SchulApp-JPW-Tafelbild"

    struct Huelle: Codable {
        var typ: String
        var version: Int
        var tafel: Tafelbild
    }

    static func daten(_ t: Tafelbild) -> Data? {
        try? SyncDocument.encoder().encode(Huelle(typ: typ, version: 2, tafel: t))
    }

    /// Liest Tafelbild-Dateien der V2 und der Web-App (V1, ohne deren Zeichnung).
    static func lesen(_ data: Data) -> Tafelbild? {
        if let h = try? SyncDocument.decoder().decode(Huelle.self, from: data), h.typ == typ {
            var t = h.tafel
            t.id = UUID()
            t.bausteine = t.bausteine.map { var b = $0; b.id = UUID(); return b }
            t.name += " (importiert)"
            t.geaendert = Date(); t.erstellt = Date(); t.geloescht = false
            return t
        }
        guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              j["typ"] as? String == typ, let board = j["board"] as? [String: Any],
              let items = board["items"] as? [[String: Any]] else { return nil }
        var t = Tafelbild(name: ((board["n"] as? String) ?? "Tafelbild") + " (importiert)")
        t.bausteine = items.compactMap(ausV1)
        return t
    }

    private static let v1Typen: [String: BausteinTyp] = [
        "clock": .uhr, "countdown": .countdown, "text": .text, "image": .bild, "qr": .qr, "today": .heute,
        "phase": .phase, "ampel": .ampel, "score": .punkte, "timer": .timer, "dice": .wuerfel, "wheel": .gluecksrad,
        "math": .kopfrechnen, "sound": .klang, "goal": .ziel, "duties": .dienste, "mood": .stimmung,
        "noise": .geraeusch, "done": .fertig, "groups": .gruppen, "note": .notiz
    ]

    private static func ausV1(_ i: [String: Any]) -> TafelBaustein? {
        guard let typ = v1Typen[(i["type"] as? String) ?? ""] else { return nil }
        func d(_ k: String) -> Double? { (i[k] as? NSNumber)?.doubleValue }
        var b = TafelBaustein.neu(typ, bei: CGPoint(x: d("x") ?? 40, y: d("y") ?? 40))
        b.w = d("w") ?? b.w; b.h = d("h") ?? b.h
        let p = i["p"] as? [String: Any] ?? [:]
        func n(_ k: String) -> Int? { (p[k] as? NSNumber)?.intValue }
        switch typ {
        case .countdown: b.text = p["t"] as? String ?? b.text; b.uhrzeit = p["u"] as? String ?? b.uhrzeit
        case .text: b.text = p["t"] as? String ?? b.text; b.schrift = (p["s"] as? NSNumber).map { $0.doubleValue / 100 } ?? b.schrift
        case .notiz: b.text = p["t"] as? String ?? b.text; b.farbe = p["c"] as? String ?? b.farbe
        case .ziel: b.text = p["t"] as? String ?? b.text; b.anzahl = n("n") ?? b.anzahl; b.stand = n("h") ?? b.stand
        case .qr: b.link = p["u"] as? String
        case .bild:
            if let src = p["src"] as? String, let komma = src.firstIndex(of: ",") {
                b.bild = Data(base64Encoded: String(src[src.index(after: komma)...]))
            }
        case .phase: b.wahl = p["ph"] as? String ?? b.wahl
        case .ampel: b.wahl = p["s"] as? String ?? b.wahl
        case .kopfrechnen: b.wahl = p["l"] as? String ?? b.wahl
        case .klang: b.wahl = p["k"] as? String ?? b.wahl; b.lautstaerke = (p["v"] as? NSNumber)?.doubleValue ?? b.lautstaerke
        case .timer: b.minuten = n("m") ?? b.minuten
        case .wuerfel: b.anzahl = n("n") ?? b.anzahl
        case .gruppen: b.anzahl = n("s") ?? b.anzahl
        case .geraeusch: b.stand = n("b") ?? b.stand
        case .gluecksrad: b.an = p["rm"] as? Bool ?? false
        case .dienste: b.liste = p["d"] as? [String] ?? b.liste
        case .punkte:
            if let t = p["t"] as? [[String: Any]] {
                b.teams = t.map { TafelTeam(name: $0["n"] as? String ?? "Team", punkte: ($0["p"] as? NSNumber)?.intValue ?? 0) }
            }
        case .stimmung: b.zaehler = (p["v"] as? [NSNumber])?.map(\.intValue) ?? b.zaehler
        case .uhr, .heute, .fertig, .abstimmung: break
        }
        return b
    }
}
