import SwiftUI
import PhotosUI
import Vision
import ImageIO
import UniformTypeIdentifiers

/// Stundenplan aus dem Foto eines gedruckten Plans erstellen. Die Texterkennung läuft komplett
/// auf dem Gerät (Apple Vision), das Foto verlässt das Gerät nicht. Vor dem Übernehmen
/// lässt sich jede erkannte Stunde prüfen und korrigieren.
struct StundenplanFotoImport: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State private var fotoAuswahl: PhotosPickerItem?
    @State private var dateiWaehlen = false
    @State private var laeuft = false
    @State private var fehler: String?
    @State private var vorschlaege: [Vorschlag] = []
    @State private var ersetzen = true

    struct Vorschlag: Identifiable {
        let id = UUID()
        var wochentag: Int
        var stunde: Int
        var klasse: UUID?
        var fach: String
        var roh: String
        var uebernehmen = true
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PhotosPicker(selection: $fotoAuswahl, matching: .images) {
                        Label("Foto aus der Mediathek wählen", systemImage: "photo")
                    }
                    Button { dateiWaehlen = true } label: { Label("Bilddatei wählen …", systemImage: "doc") }
                    if laeuft { HStack { ProgressView(); Text("Text wird erkannt …") } }
                    if let fehler { Label(fehler, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                } footer: {
                    Text("Fotografiere den gedruckten Plan möglichst gerade und vollständig, mit den Wochentagen oben und den Stundennummern (1–8) oder Uhrzeiten links. Die Erkennung läuft nur auf diesem Gerät.")
                }
                if !vorschlaege.isEmpty {
                    Section {
                        Toggle("Bisherigen Stundenplan ersetzen", isOn: $ersetzen)
                    } footer: {
                        Text("Prüfe die erkannten Stunden. Nicht erkannte Klassen oder Fächer wählst du einfach aus. Fächer und Klassen müssen unter Klassen angelegt sein.")
                    }
                    ForEach(1...5, id: \.self) { wd in
                        let tag = vorschlaege.indices.filter { vorschlaege[$0].wochentag == wd }
                        if !tag.isEmpty {
                            Section(Tag.wochentage[wd - 1]) {
                                ForEach(tag, id: \.self) { i in zeile($vorschlaege[i]) }
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Stundenplan aus Foto")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Übernehmen") { uebernehmen(); dismiss() }
                        .disabled(!vorschlaege.contains { $0.uebernehmen && $0.klasse != nil && !$0.fach.isEmpty })
                }
            }
            .onChange(of: fotoAuswahl) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) { await auswerten(data) }
                    else { fehler = "Das Foto konnte nicht geladen werden." }
                }
            }
            .fileImporter(isPresented: $dateiWaehlen, allowedContentTypes: [.image]) { r in
                guard case .success(let url) = r else { return }
                let zugriff = url.startAccessingSecurityScopedResource()
                defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) { Task { await auswerten(data) } }
                else { fehler = "Die Datei konnte nicht gelesen werden." }
            }
        }
        #if os(macOS)
        .frame(minWidth: 560, idealWidth: 620, minHeight: 620, idealHeight: 720)
        #endif
    }

    private func zeile(_ v: Binding<Vorschlag>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Toggle("\(v.wrappedValue.stunde + 1). Stunde", isOn: v.uebernehmen).fontWeight(.semibold)
                Spacer()
                if v.wrappedValue.klasse == nil || v.wrappedValue.fach.isEmpty {
                    Image(systemName: "questionmark.circle").foregroundStyle(.orange).help("Bitte ergänzen")
                }
            }
            if v.wrappedValue.uebernehmen {
                KlassePicker(klasse: v.klasse)
                FachPicker(klasse: v.wrappedValue.klasse, fach: v.fach)
            }
            Text("Erkannt: „\(v.wrappedValue.roh)“").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func uebernehmen() {
        let neu = vorschlaege.filter { $0.uebernehmen && $0.klasse != nil && !$0.fach.isEmpty }
        let jetzt = Date()
        store.aendern { d in
            for i in d.planStunden.indices where !d.planStunden[i].geloescht {
                let betroffen = ersetzen || neu.contains { $0.wochentag == d.planStunden[i].wochentag && $0.stunde == d.planStunden[i].stunde }
                if betroffen { d.planStunden[i].geloescht = true; d.planStunden[i].geaendert = jetzt }
            }
            for v in neu {
                var s = PlanStunde(wochentag: v.wochentag, stunde: v.stunde, klasse: v.klasse!, fach: v.fach)
                s.geaendert = jetzt
                d.planStunden.append(s)
            }
        }
    }

    // MARK: Auswertung

    private func auswerten(_ data: Data) async {
        laeuft = true
        fehler = nil
        defer { laeuft = false }
        do {
            let boxen = try await Task.detached { try StundenplanOCR.erkennen(data) }.value
            let zellen = try StundenplanOCR.raster(boxen)
            vorschlaege = zellen.map { z in
                let (k, f) = deuten(z.text)
                return Vorschlag(wochentag: z.wochentag, stunde: z.stunde, klasse: k, fach: f, roh: z.text)
            }
            if vorschlaege.isEmpty { fehler = "Im Foto wurden keine Stunden gefunden." }
        } catch {
            vorschlaege = []
            fehler = error.localizedDescription
        }
    }

    /// Klasse und Fach aus dem Text einer Zelle, z. B. „7a D 112“ → Klasse 7a, Deutsch.
    private func deuten(_ text: String) -> (UUID?, String) {
        let tokens = text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "&")).inverted)
            .filter { !$0.isEmpty }
        let kompakt = text.lowercased().replacingOccurrences(of: " ", with: "")
        let klasse = store.klassen
            .sorted { $0.name.count > $1.name.count }
            .first { k in
                let n = k.name.lowercased().replacingOccurrences(of: " ", with: "")
                return tokens.contains(n) || kompakt.contains(n) && n.count >= 2
            }
        var fach = ""
        for t in tokens { if let f = StundenplanOCR.fach(t) { fach = f; break } }
        if fach.isEmpty, let f = Faecher.alle.first(where: { text.localizedCaseInsensitiveContains($0) }) { fach = f }
        // Hat die Klasse nur ein Fach (z. B. Fachlehrkraft), dieses vorschlagen.
        if fach.isEmpty, let k = klasse, k.faecher.count == 1 { fach = k.faecher[0] }
        // Nur Fächer übernehmen, die bei der Klasse angelegt sind (falls Fächer gepflegt sind).
        if let k = klasse, !k.faecher.isEmpty, !fach.isEmpty, !k.faecher.contains(fach) { fach = "" }
        return (klasse?.id, fach)
    }
}

/// Texterkennung und Zuordnung zu Wochentag und Stunde.
enum StundenplanOCR {
    struct Box: Sendable {
        let text: String
        let x: Double   // Mitte, 0 = links
        let y: Double   // Mitte, 0 = oben
    }

    struct Zelle {
        let wochentag: Int
        let stunde: Int
        let text: String
    }

    enum Fehler: LocalizedError {
        case bild, keineTage, keineStunden
        var errorDescription: String? {
            switch self {
            case .bild: return "Das Bild konnte nicht gelesen werden."
            case .keineTage: return "Die Wochentage (Mo–Fr) wurden im Foto nicht gefunden. Fotografiere den Plan mit Kopfzeile."
            case .keineStunden: return "Die Stundennummern oder Uhrzeiten am linken Rand wurden nicht gefunden."
            }
        }
    }

    static func erkennen(_ data: Data) throws -> [Box] {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let bild = CGImageSourceCreateImageAtIndex(src, 0, nil) else { throw Fehler.bild }
        let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
        let o = (props?[kCGImagePropertyOrientation] as? UInt32).flatMap { CGImagePropertyOrientation(rawValue: $0) } ?? .up
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = .accurate
        req.recognitionLanguages = ["de-DE"]
        req.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: bild, orientation: o).perform([req])
        return (req.results ?? []).compactMap { obs in
            guard let t = obs.topCandidates(1).first?.string else { return nil }
            let b = obs.boundingBox
            return Box(text: t.trimmingCharacters(in: .whitespaces), x: Double(b.midX), y: Double(1 - b.midY))
        }
    }

    /// „Mo“, „Mo.“, „Montag“ → 1 …
    static func wochentag(_ t: String) -> Int? {
        let s = t.lowercased().trimmingCharacters(in: CharacterSet.letters.inverted)
        let liste = [("mo", "montag"), ("di", "dienstag"), ("mi", "mittwoch"), ("do", "donnerstag"), ("fr", "freitag")]
        return liste.firstIndex { s == $0.0 || s == $0.1 }.map { $0 + 1 }
    }

    /// „1“, „1.“, „7:45“, „07.45 – 08.30“ → Stunde 0 …
    static func stunde(_ t: String) -> Int? {
        let s = t.trimmingCharacters(in: .whitespaces)
        if let r = s.range(of: #"^\d{1,2}[:.]\d{2}"#, options: .regularExpression) {
            let teile = s[r].split(whereSeparator: { $0 == ":" || $0 == "." }).compactMap { Int($0) }
            guard teile.count == 2 else { return nil }
            let min = teile[0] * 60 + teile[1]
            let (i, abstand) = Schuljahr.stunden.enumerated().map { ($0.offset, abs($0.element.beginn - min)) }.min { $0.1 < $1.1 }!
            return abstand <= 10 ? i : nil
        }
        if let r = s.range(of: #"^\d{1,2}\.?( ?Std\.?| ?Stunde)?$"#, options: [.regularExpression, .caseInsensitive]),
           let n = Int(s[r].prefix { $0.isNumber }), (1...Schuljahr.stunden.count).contains(n) {
            return n - 1
        }
        return nil
    }

    /// Ordnet die erkannten Texte den Spalten (Wochentage) und Zeilen (Stunden) zu.
    static func raster(_ boxen: [Box]) throws -> [Zelle] {
        var spalten: [Int: Double] = [:]
        for b in boxen { if let w = wochentag(b.text), spalten[w] == nil { spalten[w] = b.x } }
        guard spalten.count >= 3 else { throw Fehler.keineTage }
        let kopfY = boxen.filter { wochentag($0.text) != nil }.map(\.y).max() ?? 0
        let ersteSpalte = spalten.values.min() ?? 0
        let abstand = spalten.count > 1 ? (spalten.values.max()! - ersteSpalte) / Double(spalten.count - 1) : 0.15
        // Fehlende Wochentage ergänzen (gleichmäßiger Abstand).
        if let mo = spalten.min(by: { $0.key < $1.key }) {
            for w in 1...5 where spalten[w] == nil { spalten[w] = mo.value + Double(w - mo.key) * abstand }
        }
        var zeilen: [Int: Double] = [:]
        for b in boxen where b.x < ersteSpalte - abstand * 0.35 && b.y > kopfY {
            if let s = stunde(b.text), zeilen[s] == nil { zeilen[s] = b.y }
        }
        guard zeilen.count >= 2 else { throw Fehler.keineStunden }
        let zAbstand = (zeilen.values.max()! - zeilen.values.min()!) / Double(max((zeilen.keys.max()! - zeilen.keys.min()!), 1))

        var texte: [String: [(Double, Double, String)]] = [:]
        for b in boxen where b.y > kopfY + zAbstand * 0.2 && b.x > ersteSpalte - abstand * 0.5 {
            guard wochentag(b.text) == nil else { continue }
            let (w, dx) = spalten.map { ($0.key, abs($0.value - b.x)) }.min { $0.1 < $1.1 }!
            let (s, dy) = zeilen.map { ($0.key, abs($0.value - b.y)) }.min { $0.1 < $1.1 }!
            guard dx <= abstand * 0.6, dy <= zAbstand * 0.65 else { continue }
            texte["\(w)-\(s)", default: []].append((b.y, b.x, b.text))
        }
        return texte.compactMap { schluessel, t in
            let teile = schluessel.split(separator: "-").compactMap { Int($0) }
            guard teile.count == 2 else { return nil }
            let text = t.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map(\.2).joined(separator: " ")
            return Zelle(wochentag: teile[0], stunde: teile[1], text: text)
        }
        .sorted { ($0.wochentag, $0.stunde) < ($1.wochentag, $1.stunde) }
    }

    /// Übliche Fachkürzel an der Mittelschule → Fach nach LehrplanPLUS.
    static func fach(_ token: String) -> String? {
        let t = token.lowercased().replacingOccurrences(of: ".", with: "")
        let karte: [String: String] = [
            "d": "Deutsch", "de": "Deutsch", "deu": "Deutsch", "deutsch": "Deutsch",
            "m": "Mathematik", "ma": "Mathematik", "mat": "Mathematik", "mathe": "Mathematik", "mathematik": "Mathematik",
            "e": "Englisch", "en": "Englisch", "eng": "Englisch", "engl": "Englisch", "englisch": "Englisch",
            "gpg": "Geschichte/Politik/Geographie", "nt": "Natur und Technik",
            "wib": "Wirtschaft und Beruf", "w&b": "Wirtschaft und Beruf",
            "t": "Technik", "te": "Technik", "tech": "Technik", "technik": "Technik",
            "wik": "Wirtschaft und Kommunikation", "es": "Ernährung und Soziales",
            "k": "Katholische Religionslehre", "kr": "Katholische Religionslehre", "rk": "Katholische Religionslehre",
            "krel": "Katholische Religionslehre", "kath": "Katholische Religionslehre",
            "ev": "Evangelische Religionslehre", "er": "Evangelische Religionslehre", "evr": "Evangelische Religionslehre",
            "evrel": "Evangelische Religionslehre",
            "eth": "Ethik", "ethik": "Ethik",
            "sp": "Sport", "spm": "Sport", "spw": "Sport", "sm": "Sport", "sw": "Sport", "sport": "Sport",
            "mu": "Musik", "musik": "Musik", "ku": "Kunst", "kunst": "Kunst",
            "daz": "Deutsch als Zweitsprache", "wp": "Wochenplan", "wochenplan": "Wochenplan",
            "hsu": "Heimat- und Sachunterricht", "wg": "Werken und Gestalten", "w&g": "Werken und Gestalten",
            "orth": "Orthodoxe Religionslehre", "or": "Orthodoxe Religionslehre",
            "iu": "Islamischer Unterricht", "isl": "Islamischer Unterricht",
            "fö": "Förderunterricht", "fu": "Förderunterricht", "förder": "Förderunterricht", "förderunterricht": "Förderunterricht",
            "klr": "Klassenrat", "klassenrat": "Klassenrat", "spr": "Sprechstunde", "sprechstunde": "Sprechstunde"
        ]
        return karte[t]
    }
}
