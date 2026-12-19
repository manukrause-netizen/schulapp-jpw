import SwiftUI
import ImageIO
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#endif

// MARK: - Modell

/// Ordnerstruktur für die Schüler-Spaces (Fächer mit beliebig vielen Unterordnern).
struct OrdnerKnoten: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var kinder: [OrdnerKnoten] = []
}

extension Array where Element == OrdnerKnoten {
    func gueltig(_ p: [Int]) -> Bool {
        guard let i = p.first, indices.contains(i) else { return false }
        return p.count == 1 || self[i].kinder.gueltig([Int](p.dropFirst()))
    }

    subscript(pfad p: [Int]) -> OrdnerKnoten {
        get { p.count == 1 ? self[p[0]] : self[p[0]].kinder[pfad: [Int](p.dropFirst())] }
        set {
            if p.count == 1 { self[p[0]] = newValue } else { self[p[0]].kinder[pfad: [Int](p.dropFirst())] = newValue }
        }
    }

    mutating func entferne(pfad p: [Int]) {
        if p.count == 1 { remove(at: p[0]) } else { self[p[0]].kinder.entferne(pfad: [Int](p.dropFirst())) }
    }

    /// Ordner (mit Unterordnern) per Pfad wie „Mathematik/Brüche“ aus der Struktur nehmen; true, wenn gefunden.
    @discardableResult
    mutating func entferne(pfad: String) -> Bool {
        let teile = pfad.split(separator: "/").map(String.init)
        guard let erster = teile.first,
              let i = firstIndex(where: { Austeilen.sauber($0.name) == erster }) else { return false }
        if teile.count == 1 { remove(at: i); return true }
        return self[i].kinder.entferne(pfad: teile.dropFirst().joined(separator: "/"))
    }

    /// Alle Ordnerpfade, z. B. „Mathematik“, „Mathematik/Brüche“.
    func pfade(_ vor: String = "") -> [String] {
        flatMap { k -> [String] in
            let n = Austeilen.sauber(k.name)
            guard !n.isEmpty else { return [] }
            return [vor + n] + k.kinder.pfade(vor + n + "/")
        }
    }
}

struct AusteilDatei: Identifiable {
    let id = UUID()
    let daten: Data
    let original: String
    var name: String
    var ext: String
    /// Diese Datei beim Austeilen in PDF umwandeln (nur wirksam, wenn `umwandelbar`).
    var pdf = false
    var istBild: Bool { Austeilen.bildEndungen.contains(ext.lowercased()) }
    var istPDF: Bool { ext.lowercased() == ".pdf" }
    /// Lässt sich auf diesem Gerät in PDF umwandeln (Bilder immer, sonst laut PDFWandler).
    var umwandelbar: Bool { !istPDF && (istBild || PDFWandler.kann(ext)) }
}

struct LogZeile: Identifiable {
    enum Art { case normal, leise, fehler, ok }
    let id = UUID()
    let text: String
    let art: Art
}

/// Gemeinsamer Zustand der drei Bereiche Austeilen, Ordner und Schüler anlegen.
@MainActor
final class Austeilen: ObservableObject {
    nonisolated static let bildEndungen: Set<String> = [".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".heic", ".heif"]
    nonisolated static let standardOrdner = ["Mathematik", "Deutsch", "Englisch", "Informatik", "Religion-Ethik", "GPG", "NT",
                                 "Kunst", "Musik", "ES", "TE", "WiB"]

    @Published var spaces: [DriveSpace] = []
    @Published var laedt = true
    @Published var fehler: String?
    @Published var klasse: String { didSet { UserDefaults.standard.set(klasse, forKey: "v2.austeilKlasse") } }
    @Published var baum: [OrdnerKnoten] { didSet { baumSpeichern() } }
    @Published var log: [LogZeile] = []
    @Published var fortschritt: Double?
    @Published var laeuft = false

    init() {
        klasse = UserDefaults.standard.string(forKey: "v2.austeilKlasse") ?? ""
        if let d = UserDefaults.standard.data(forKey: "v2.austeilOrdner"),
           let b = try? JSONDecoder().decode([OrdnerKnoten].self, from: d) {
            baum = b
        } else {
            baum = Self.standardOrdner.map { OrdnerKnoten(name: $0) }
        }
    }

    private func baumSpeichern() {
        if let d = try? JSONEncoder().encode(baum) { UserDefaults.standard.set(d, forKey: "v2.austeilOrdner") }
    }

    nonisolated static func sauber(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "[\\\\/:*?\"<>|]", with: "-", options: .regularExpression)
    }

    var klassen: [String] {
        Array(Set(spaces.compactMap(\.klasse))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func schueler(_ k: String? = nil) -> [DriveSpace] {
        let k = k ?? klasse
        return spaces.filter { $0.klasse == k }
            .sorted { $0.schueler.localizedStandardCompare($1.schueler) == .orderedAscending }
    }

    func laden() async {
        laedt = true
        defer { laedt = false }
        do {
            spaces = try await DriveAPI.spaces()
            fehler = nil
            if !klassen.contains(klasse) { klasse = klassen.first ?? "" }
        } catch { fehler = error.localizedDescription }
    }

    func neuerLauf() {
        log = []
        fortschritt = 0
        laeuft = true
    }

    func schreibe(_ text: String, _ art: LogZeile.Art = .normal) { log.append(LogZeile(text: text, art: art)) }

    /// Datei oder Ordner bei allen Schülern der Klasse löschen (mit Protokoll im Ergebnis).
    func loeschenBeiAllen(_ pfad: String, _ anzeige: String) async {
        let sch = schueler()
        guard !pfad.isEmpty, !sch.isEmpty else { return }
        neuerLauf()
        defer { laeuft = false }
        var weg = 0, fehler = 0
        for (i, s) in sch.enumerated() {
            do {
                if try await DriveAPI.loeschen(s, pfad) { weg += 1; schreibe("\(s.schueler) – gelöscht") }
                else { schreibe("\(s.schueler) – nicht vorhanden", .leise) }
            } catch {
                schreibe("\(s.schueler) – \(error.localizedDescription)", .fehler)
                fehler += 1
            }
            fortschritt = Double(i + 1) / Double(sch.count)
        }
        schreibe(fehler > 0 ? "Fertig mit \(fehler) Fehler(n)" : "„\(anzeige)“ bei \(weg) Schüler(n) gelöscht",
                 fehler > 0 ? .fehler : .ok)
    }

    /// Ordnerinhalt bei allen Schülern gleichzeitig lesen.
    func listeBeiAllen(_ schueler: [DriveSpace], _ pfad: String) async -> [String: [DriveEintrag]] {
        await withTaskGroup(of: (String, [DriveEintrag]).self) { gruppe in
            for s in schueler {
                gruppe.addTask { @MainActor in
                    (s.id, (try? await DriveAPI.liste(s, pfad)) ?? [])
                }
            }
            var r: [String: [DriveEintrag]] = [:]
            for await (id, e) in gruppe { r[id] = e }
            return r
        }
    }

    /// „03 Arbeitsblatt.pdf“ → „Arbeitsblatt.pdf“
    nonisolated static func ohneNummer(_ n: String) -> String {
        n.replacingOccurrences(of: "^\\d{1,3}[ _.-]+", with: "", options: .regularExpression)
    }

    nonisolated static func nummer(_ n: String) -> Int? {
        guard let r = n.range(of: "^\\d{1,3}(?=[ _.-])", options: .regularExpression) else { return nil }
        return Int(n[r])
    }

    nonisolated static func mime(_ name: String) -> String {
        UTType(filenameExtension: (name as NSString).pathExtension)?.preferredMIMEType ?? "application/octet-stream"
    }

    /// Foto als einseitiges A4-PDF (hoch oder quer, wie im Austeiltool aus Version 1).
    nonisolated static func bildAlsPDF(_ daten: Data) throws -> Data {
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceThumbnailMaxPixelSize: 2400,
                                     kCGImageSourceCreateThumbnailWithTransform: true]
        guard let quelle = CGImageSourceCreateWithData(daten as CFData, nil),
              let bild = CGImageSourceCreateThumbnailAtIndex(quelle, 0, opts as CFDictionary) else {
            throw DriveFehler.http(0, "Bild lässt sich nicht öffnen")
        }
        let w = CGFloat(bild.width), h = CGFloat(bild.height)
        var seite = w > h ? CGRect(x: 0, y: 0, width: 841.89, height: 595.28) : CGRect(x: 0, y: 0, width: 595.28, height: 841.89)
        let aus = NSMutableData()
        guard let ziel = CGDataConsumer(data: aus as CFMutableData),
              let ctx = CGContext(consumer: ziel, mediaBox: &seite, nil) else { throw DriveFehler.http(0, "PDF-Fehler") }
        ctx.beginPDFPage(nil)
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(seite)
        let f = min((seite.width - 40) / w, (seite.height - 40) / h)
        ctx.draw(bild, in: CGRect(x: (seite.width - w * f) / 2, y: (seite.height - h * f) / 2, width: w * f, height: h * f))
        ctx.endPDFPage()
        ctx.closePDF()
        return aus as Data
    }
}

// MARK: - Hauptansicht

struct AusteilenView: View {
    enum Bereich: String, CaseIterable, Identifiable {
        case austeilen = "Austeilen", ordner = "Ordner", schueler = "Schüler anlegen"
        var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @StateObject private var m = Austeilen()
    @State private var bereich: Bereich = .austeilen
    @Environment(\.imOrt) private var imOrt

    var body: some View {
        NavHuelle {
            Group {
                if m.laedt && m.spaces.isEmpty {
                    ProgressView("ByCS-Drive wird gelesen …").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let f = m.fehler, m.spaces.isEmpty {
                    ContentUnavailableView {
                        Label("Keine Verbindung", systemImage: "exclamationmark.icloud")
                    } description: {
                        Text(f)
                    } actions: {
                        Button("Erneut versuchen") { Task { await m.laden() } }
                    }
                } else {
                    VStack(spacing: 0) {
                        Picker("Bereich", selection: $bereich) {
                            ForEach(Bereich.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(maxWidth: 520)
                        .disabled(m.laeuft)
                        .padding(.vertical, 10)
                        Divider()
                        switch bereich {
                        case .austeilen: AusteilBereich(m: m)
                        case .ordner: OrdnerBereich(m: m)
                        case .schueler: SchuelerAnlegenBereich(m: m)
                        }
                    }
                }
            }
            .navigationTitle("Austeilen")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if !imOrt {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fertig") { dismiss() }.disabled(m.laeuft)
                    }
                }
            }
            .onChange(of: bereich) { _, _ in m.log = []; m.fortschritt = nil }
        }
        .task { await m.laden() }
        #if os(macOS)
        .frame(minWidth: 960, idealWidth: 1120, minHeight: 640, idealHeight: 780)
        #endif
    }
}

/// Zwei Spalten, jede scrollt für sich und zeigt einen Scrollbalken.
struct ZweiSpalten<Links: View, Rechts: View>: View {
    /// iPad: Griffe zum Sortieren (`.onMove`) in der linken Spalte immer zeigen.
    var linksSortierbar = false
    @ViewBuilder var links: Links
    @ViewBuilder var rechts: Rechts

    var body: some View {
        HStack(spacing: 0) {
            Form { links }.formStyle(.grouped).scrollIndicators(.visible).scrollbalken()
                #if os(iOS)
                .environment(\.editMode, .constant(linksSortierbar ? .active : .inactive))
                #endif
            Divider()
            Form { rechts }.formStyle(.grouped).scrollIndicators(.visible).scrollbalken()
        }
    }
}

/// Klassenauswahl mit Schülerzahl.
struct KlassenPicker: View {
    @ObservedObject var m: Austeilen
    var body: some View {
        Picker("Klasse", selection: $m.klasse) {
            if m.klassen.isEmpty { Text("keine").tag("") }
            ForEach(m.klassen, id: \.self) { k in Text("\(k) · \(m.schueler(k).count) Schüler").tag(k) }
        }
        .pickerStyle(.menu)
    }
}

/// Ergebnis eines Laufs mit Fortschrittsbalken.
struct ErgebnisAbschnitt: View {
    @ObservedObject var m: Austeilen
    var body: some View {
        if let f = m.fortschritt {
            Section("Ergebnis") {
                ProgressView(value: f).tint(.accentColor)
                ForEach(m.log) { z in
                    Text(z.text)
                        .foregroundStyle(z.art == .fehler ? Palette.terrakotta : z.art == .ok ? Color.accentColor
                                         : z.art == .leise ? Color.secondary : Color.primary)
                        .fontWeight(z.art == .ok ? .semibold : .regular)
                }
            }
        }
    }
}

struct GrosserKnopf: View {
    let titel: String
    let aktiv: Bool
    let aktion: () -> Void
    var body: some View {
        Section {
            Button(action: aktion) {
                Text(titel).fontWeight(.semibold).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!aktiv)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }
}

// MARK: - Austeilen

struct AusteilBereich: View {
    @ObservedObject var m: Austeilen
    @State private var dateien: [AusteilDatei] = []
    @AppStorage("v2.austeilZiel") private var ziel = ""
    @AppStorage("v2.austeilNummer") private var nummerieren = true
    @AppStorage("v2.austeilPDF") private var alsPDF = true
    @AppStorage("v2.austeilAllesPDF") private var allesPDF = false
    @State private var zielOrdner: [String] = []
    @State private var vorhanden: [String: Int] = [:]
    @State private var vorhandenLaedt = false
    @State private var waehlen = false
    @State private var meinDrive = false
    @State private var fragen = false
    @State private var ziehen = false
    @State private var dateiFehler: String?
    @State private var ordnerLaedt = false
    /// Zum Löschen vorgemerkt (Sicherheitsabfrage): ausgeteilte Datei im Zielordner bzw. der Zielordner selbst.
    @State private var loeschDatei: String?
    @State private var loeschOrdner = false
    /// Zähler zum Neuladen von Ordnern und „Schon in …“ (Knopf, Rückkehr in die App).
    @State private var stand = 0
    @Environment(\.scenePhase) private var phase

    /// Wird die Datei beim Austeilen in ein PDF umgewandelt? (Für jede Datei einzeln wählbar.)
    private func wirdPDF(_ d: AusteilDatei) -> Bool { d.umwandelbar && d.pdf }

    /// Neue Dateien übernehmen; PDF-Umwandlung nach der zuletzt gewählten Voreinstellung.
    private func aufnehmen(_ neu: [AusteilDatei]) {
        dateien.append(contentsOf: neu.map { d in
            var d = d
            d.pdf = d.istBild ? (alsPDF || allesPDF) : allesPDF
            return d
        })
    }

    /// Schalter „Alle in PDF umwandeln“: an, wenn alle umwandelbaren Dateien umgewandelt werden.
    private var allePDF: Binding<Bool> {
        Binding(get: {
            let u = dateien.filter(\.umwandelbar)
            return u.isEmpty ? allesPDF : u.allSatisfy(\.pdf)
        }, set: { an in
            allesPDF = an
            for i in dateien.indices where dateien[i].umwandelbar { dateien[i].pdf = an }
        })
    }

    private var reihenfolgeHinweis: String {
        #if os(macOS)
        let wie = "Ziehen oder Rechtsklick › Nach oben/unten ändert die Reihenfolge"
        #else
        let wie = "Am Griff ziehen ändert die Reihenfolge"
        #endif
        return wie + (nummerieren ? " – in dieser Reihenfolge werden die Dateien nummeriert."
                                  : " – in dieser Reihenfolge werden die Dateien ausgeteilt.")
    }

    private func verschieben(_ d: AusteilDatei, um schritt: Int) {
        guard let i = dateien.firstIndex(where: { $0.id == d.id }) else { return }
        let j = i + schritt
        guard dateien.indices.contains(j) else { return }
        dateien.swapAt(i, j)
    }

    private func zielName(_ d: AusteilDatei, pdf: Bool? = nil) -> String {
        let n = Austeilen.sauber(d.name)
        return (n.isEmpty ? (d.original as NSString).deletingPathExtension : n) + ((pdf ?? wirdPDF(d)) ? ".pdf" : d.ext)
    }

    /// Dateien, die trotz „Alle in PDF umwandeln“ unverändert bleiben.
    private var nichtUmwandelbar: [AusteilDatei] {
        allePDF.wrappedValue ? dateien.filter { !$0.istPDF && !$0.umwandelbar } : []
    }

    private func schonDa(_ name: String) -> Int {
        max(vorhanden[name] ?? 0, vorhanden.filter { Austeilen.ohneNummer($0.key) == name }.map(\.value).max() ?? 0)
    }

    private var anzahl: Int { m.schueler().count }

    var body: some View {
        ZweiSpalten(linksSortierbar: dateien.count > 1) {
            dateienAbschnitt
        } rechts: {
            Section("An") { KlassenPicker(m: m) }
            Section {
                Picker("Ordner", selection: $ziel) {
                    Text("Oberste Ebene").tag("")
                    ForEach(zielOrdner, id: \.self) { p in Text(p.replacingOccurrences(of: "/", with: " › ")).tag(p) }
                }
                .pickerStyle(.menu)
                .disabled(ordnerLaedt)
                Toggle("Fortlaufend nummerieren", isOn: $nummerieren)
                if !ziel.isEmpty && anzahl > 0 {
                    Button(role: .destructive) { loeschOrdner = true } label: {
                        Label("Ordner „\((ziel as NSString).lastPathComponent)“ bei allen löschen …", systemImage: "trash")
                            .foregroundStyle(Palette.terrakotta)
                    }
                    .disabled(m.laeuft || ordnerLaedt)
                }
            } header: {
                HStack {
                    Text("In Ordner")
                    Spacer()
                    if ordnerLaedt || vorhandenLaedt {
                        ProgressView().controlSize(.small)
                    } else {
                        Button { stand += 1 } label: { Image(systemName: "arrow.clockwise") }
                            .buttonStyle(.borderless)
                            .help("Ordner und Dateien neu aus dem ByCS-Drive laden")
                    }
                }
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                if !ordnerLaedt && zielOrdner.isEmpty && anzahl > 0 {
                    Text("In den Schüler-Spaces gibt es noch keine Ordner. Unter „Ordner“ kannst du sie anlegen.")
                }
                Text(nummerieren
                     ? "Die Dateien bekommen die nächste freie Nummer im Ordner, z. B. „03 \(dateien.first.map { zielName($0) } ?? "Arbeitsblatt.pdf")“. Schon ausgeteilte Dateien werden übersprungen."
                     : "Dateien behalten ihren Namen. Schon vorhandene Dateien werden übersprungen.")
                }
            }
            Section {
                if vorhandenLaedt {
                    HStack { ProgressView().controlSize(.small); Text("Lade …").foregroundStyle(.secondary) }
                } else if anzahl == 0 {
                    Text("Keine Schüler in dieser Klasse.").foregroundStyle(.secondary)
                } else if vorhanden.isEmpty {
                    Text("Noch nichts ausgeteilt.").foregroundStyle(.secondary)
                } else {
                    ForEach(vorhanden.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }, id: \.self) { n in
                        let z = vorhanden[n] ?? 0
                        HStack {
                            Image(systemName: "doc").foregroundStyle(.secondary)
                            Text(n).lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Text(z >= anzahl ? "bei allen" : "\(z) von \(anzahl)")
                                .foregroundStyle(z >= anzahl ? Color.secondary : Palette.kupfer)
                            Button { loeschDatei = n } label: {
                                Image(systemName: "trash").foregroundStyle(Palette.terrakotta)
                            }
                            .buttonStyle(.borderless)
                            .disabled(m.laeuft)
                            .help("Bei allen Schülern löschen")
                        }
                        .contextMenu {
                            Button("Bei allen Schülern löschen …", systemImage: "trash", role: .destructive) { loeschDatei = n }
                        }
                    }
                }
            } header: {
                Text("Schon in " + (ziel.isEmpty ? "oberster Ebene" : ziel.replacingOccurrences(of: "/", with: " › ")))
            }
            GrosserKnopf(titel: anzahl > 0 ? "An \(anzahl) Schüler austeilen" : "Austeilen",
                         aktiv: anzahl > 0 && !dateien.isEmpty && !m.laeuft) { fragen = true }
            ErgebnisAbschnitt(m: m)
        }
        .task(id: "\(m.klasse)|\(stand)") { await zielOrdnerLaden() }
        .task(id: "\(m.klasse)|\(ziel)|\(stand)") { await vorhandenLaden() }
        .onChange(of: phase) { _, neu in if neu == .active { stand += 1 } }
        .fileImporter(isPresented: $waehlen, allowedContentTypes: [.item], allowsMultipleSelection: true) { r in
            if case let .success(urls) = r { hinzufuegen(urls) }
        }
        .sheet(isPresented: $meinDrive) {
            MeinDriveAuswahl { neu in aufnehmen(neu) }
        }
        .confirmationDialog("„\(loeschDatei ?? "")“ bei allen \(anzahl) Schülern der \(m.klasse) löschen?",
                            isPresented: Binding(get: { loeschDatei != nil }, set: { if !$0 { loeschDatei = nil } }),
                            titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                guard let n = loeschDatei else { return }
                loeschDatei = nil
                Task {
                    await m.loeschenBeiAllen(ziel.isEmpty ? n : ziel + "/" + n, n)
                    // Sofort aus „Schon in …“ nehmen, dann frisch vom Drive laden.
                    vorhanden = vorhanden.filter { $0.key != n }
                    await neuLadenNachLoeschen()
                }
            }
            Button("Abbrechen", role: .cancel) { loeschDatei = nil }
        } message: {
            Text("Die Datei verschwindet aus allen Schüler-Spaces, auch wenn ein Kind schon darin gearbeitet hat.")
        }
        .confirmationDialog("Ordner „\(ziel.replacingOccurrences(of: "/", with: " › "))“ bei allen \(anzahl) Schülern der \(m.klasse) löschen?",
                            isPresented: $loeschOrdner, titleVisibility: .visible) {
            Button("Ordner mit Inhalt löschen", role: .destructive) {
                let p = ziel
                Task {
                    await m.loeschenBeiAllen(p, p.replacingOccurrences(of: "/", with: " › "))
                    // Gelöschten Ordner überall verschwinden lassen: Auswahl, Ordnerliste und gespeicherte Struktur
                    // (sonst würde „Ordner anlegen“ ihn wieder erzeugen).
                    zielOrdner.removeAll { $0 == p || $0.hasPrefix(p + "/") }
                    ziel = (p as NSString).deletingLastPathComponent
                    if !zielOrdner.contains(ziel) { ziel = "" }
                    m.baum.entferne(pfad: p)
                    vorhanden = [:]
                    await neuLadenNachLoeschen()
                }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Gelöscht wird der Ordner samt allen Dateien und Unterordnern darin, auch die Arbeiten der Schüler.")
        }
        .confirmationDialog("\(dateien.count) Datei(en) an \(anzahl) Schüler der \(m.klasse) austeilen?",
                            isPresented: $fragen, titleVisibility: .visible) {
            Button("Austeilen") { Task { await austeilen() } }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    @ViewBuilder private var dateienAbschnitt: some View {
        Section {
            Button { waehlen = true } label: { Label("Dateien auswählen …", systemImage: "doc.badge.plus") }
            Button { meinDrive = true } label: { Label("Aus meinem ByCS-Drive …", systemImage: "icloud") }
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(ziehen ? Color.accentColor : Color.secondary.opacity(0.4),
                              style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                .frame(height: 90)
                .overlay {
                    Label("Dateien hierher ziehen", systemImage: "arrow.down.doc")
                        .foregroundStyle(ziehen ? Color.accentColor : Color.secondary)
                }
                .dropDestination(for: URL.self) { urls, _ in hinzufuegen(urls); return !urls.isEmpty } isTargeted: { ziehen = $0 }
            if let dateiFehler { Text(dateiFehler).foregroundStyle(Palette.terrakotta) }
        } header: {
            Text("Dateien")
        }
        if !dateien.isEmpty {
            Section {
                ForEach($dateien) { $d in
                    HStack(spacing: 10) {
                        Button { dateien.removeAll { $0.id == d.id } } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(Palette.terrakotta)
                        }
                        .buttonStyle(.borderless)
                        if dateien.count > 1 {
                            Text("\((dateien.firstIndex { $0.id == d.id } ?? 0) + 1).")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        TextField((d.original as NSString).deletingPathExtension, text: $d.name)
                        Text(wirdPDF(d) ? ".pdf" : d.ext).foregroundStyle(wirdPDF(d) && !d.istPDF ? Color.accentColor : .secondary)
                        if d.umwandelbar {
                            Button { d.pdf.toggle() } label: {
                                Label("PDF", systemImage: d.pdf ? "checkmark.circle.fill" : "circle")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(d.pdf ? Color.accentColor : Color.secondary)
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(Capsule().fill(d.pdf ? Color.accentColor.opacity(0.14) : Color.secondary.opacity(0.1)))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.borderless)
                            .help(d.pdf ? "Wird als PDF ausgeteilt – antippen, um das Original auszuteilen"
                                        : "Wird im Original ausgeteilt – antippen, um in PDF umzuwandeln")
                        }
                        if schonDa(zielName(d)) > 0 {
                            Text("schon da")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Capsule().fill(Color.accentColor.opacity(0.14)))
                                .help("Liegt schon bei \(schonDa(zielName(d))) Schüler(n) – wird dort übersprungen")
                        }
                    }
                    .contextMenu {
                        Button("Nach oben", systemImage: "arrow.up") { verschieben(d, um: -1) }
                            .disabled(dateien.first?.id == d.id)
                        Button("Nach unten", systemImage: "arrow.down") { verschieben(d, um: 1) }
                            .disabled(dateien.last?.id == d.id)
                        if d.umwandelbar {
                            Button(d.pdf ? "Original austeilen" : "In PDF umwandeln", systemImage: "doc.richtext") { d.pdf.toggle() }
                        }
                        Button("Entfernen", systemImage: "trash", role: .destructive) { dateien.removeAll { $0.id == d.id } }
                    }
                }
                .onMove { dateien.move(fromOffsets: $0, toOffset: $1) }
                if dateien.contains(where: { !$0.istPDF }) { Toggle("Alle in PDF umwandeln", isOn: allePDF) }
            } header: {
                Text("Ausgewählt (\(dateien.count))")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Namen antippen zum Ändern – so heißt die Datei dann bei den Schülern. „PDF“ antippen: nur diese Datei umwandeln oder im Original austeilen.")
                    if dateien.count > 1 { Text(reihenfolgeHinweis) }
                    if !nichtUmwandelbar.isEmpty {
                        Text(nichtUmwandelbar.map(\.original).joined(separator: ", ")
                             + (nichtUmwandelbar.count == 1 ? " lässt" : " lassen")
                             + " sich auf diesem Gerät nicht in PDF umwandeln und " + (nichtUmwandelbar.count == 1 ? "wird" : "werden")
                             + " unverändert ausgeteilt.")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
    }

    private func hinzufuegen(_ urls: [URL]) {
        dateiFehler = nil
        for url in urls {
            let zugriff = url.startAccessingSecurityScopedResource()
            defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
            guard let daten = try? Data(contentsOf: url) else { dateiFehler = "„\(url.lastPathComponent)“ lässt sich nicht lesen."; continue }
            aufnehmen([Self.datei(name: url.lastPathComponent, daten: daten)])
        }
    }

    static func datei(name: String, daten: Data) -> AusteilDatei {
        let ext = (name as NSString).pathExtension
        return AusteilDatei(daten: daten, original: name, name: (name as NSString).deletingPathExtension,
                            ext: ext.isEmpty ? "" : "." + ext)
    }

    /// Nur Ordner, die es im ByCS-Drive gerade wirklich gibt (beim ersten Schüler der Klasse, bis 4 Ebenen).
    /// Gelöschte Ordner verschwinden so sofort aus der Auswahl.
    private func zielOrdnerLaden() async {
        ordnerLaedt = true
        defer { ordnerLaedt = false }
        var gefunden: [String] = []
        if let erster = m.schueler().first {
            // Oberste Ebene nicht lesbar (z. B. abgemeldet) → alte Auswahl behalten statt still nach oben auszuteilen.
            guard let oben = try? await DriveAPI.liste(erster, "") else { return }
            func rein(_ pfad: String, _ tiefe: Int, _ liste: [DriveEintrag]? = nil) async {
                let inhalt: [DriveEintrag]
                if let liste { inhalt = liste } else { inhalt = (try? await DriveAPI.liste(erster, pfad)) ?? [] }
                for e in inhalt
                    .sorted(by: { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) where e.ordner {
                    let p = pfad.isEmpty ? e.name : pfad + "/" + e.name
                    gefunden.append(p)
                    if tiefe < 4 { await rein(p, tiefe + 1) }
                }
            }
            await rein("", 1, oben)
        }
        guard !Task.isCancelled else { return }
        zielOrdner = gefunden
        if !ziel.isEmpty && !gefunden.contains(ziel) { ziel = "" }
    }

    /// Nach dem Löschen neu laden; der Drive meldet Löschungen manchmal erst mit kurzer Verzögerung.
    private func neuLadenNachLoeschen() async {
        stand += 1
        try? await Task.sleep(for: .seconds(2))
        stand += 1
    }

    private func vorhandenLaden() async {
        let sch = m.schueler()
        guard !sch.isEmpty else { vorhanden = [:]; return }
        vorhandenLaedt = true
        let r = await m.listeBeiAllen(sch, ziel)
        var zaehler: [String: Int] = [:]
        for e in r.values.joined() where !e.ordner { zaehler[e.name, default: 0] += 1 }
        vorhanden = zaehler
        vorhandenLaedt = false
    }

    private func austeilen() async {
        let sch = m.schueler(), pfad = ziel
        m.neuerLauf()
        defer { m.laeuft = false }
        var bestand: [String: Set<String>] = [:]
        var hoechste = 0
        let listen = await m.listeBeiAllen(sch, pfad)
        for s in sch {
            let namen = (listen[s.id] ?? []).map(\.name)
            bestand[s.id] = Set(namen + namen.map(Austeilen.ohneNummer))
            for n in namen { if let z = Austeilen.nummer(n) { hoechste = max(hoechste, z) } }
        }
        let offen = dateien.filter { d in sch.contains { !(bestand[$0.id] ?? []).contains(zielName(d)) } }
        let breite = max(2, String(hoechste + offen.count).count)
        struct Teil { var daten: Data; var basis: String; var name: String; var weg = false }
        func vollName(_ i: Int, _ basis: String) -> String {
            nummerieren ? String(repeating: "0", count: max(0, breite - String(hoechste + 1 + i).count))
                + "\(hoechste + 1 + i) " + basis : basis
        }
        var teile: [Teil] = offen.enumerated().map { i, d in
            Teil(daten: d.daten, basis: zielName(d), name: vollName(i, zielName(d)))
        }
        for i in teile.indices where wirdPDF(offen[i]) {
            if offen[i].istBild {
                do { teile[i].daten = try Austeilen.bildAlsPDF(teile[i].daten) } catch {
                    m.schreibe("\(teile[i].basis): \(error.localizedDescription)", .fehler)
                    teile[i].weg = true
                }
                continue
            }
            m.schreibe("Wandle „\(offen[i].original)“ in PDF um …", .leise)
            do {
                teile[i].daten = try await PDFWandler.pdf(teile[i].daten, endung: offen[i].ext)
            } catch {
                // Nicht umwandelbar: Original austeilen und kurz melden.
                let basis = zielName(offen[i], pdf: false)
                teile[i].basis = basis
                teile[i].name = vollName(i, basis)
                m.schreibe("Hinweis: „\(offen[i].original)“ – \(error.localizedDescription), wird unverändert ausgeteilt")
            }
        }
        for d in offen where allePDF.wrappedValue && !d.istPDF && !d.umwandelbar {
            m.schreibe("Hinweis: „\(d.original)“ – Format lässt sich hier nicht umwandeln, wird unverändert ausgeteilt")
        }
        var fehler = 0
        for (i, s) in sch.enumerated() {
            do {
                if !pfad.isEmpty { try await DriveAPI.ordnerAnlegen(s, pfad) }
                var n = 0
                let da = bestand[s.id] ?? []
                for t in teile where !t.weg && !da.contains(t.basis) && !da.contains(t.name) {
                    _ = try await DriveAPI.speichern(s, pfad.isEmpty ? t.name : pfad + "/" + t.name, t.daten,
                                                     typ: Austeilen.mime(t.name))
                    n += 1
                }
                m.schreibe("\(s.schueler) – " + (n > 0 ? "\(n) Datei(en)" : "schon vorhanden"), n > 0 ? .normal : .leise)
            } catch {
                m.schreibe("\(s.schueler) – \(error.localizedDescription)", .fehler)
                fehler += 1
            }
            m.fortschritt = Double(i + 1) / Double(max(sch.count, 1))
        }
        m.schreibe(fehler > 0 ? "Fertig mit \(fehler) Fehler(n)"
                   : teile.isEmpty ? "Alles war schon ausgeteilt"
                   : "Fertig · " + teile.map(\.name).joined(separator: ", "), fehler > 0 ? .fehler : .ok)
        stand += 1
    }
}

/// Dateien aus dem eigenen ByCS-Drive zum Austeilen wählen.
struct MeinDriveAuswahl: View {
    let fertig: ([AusteilDatei]) -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStorage("v2.austeilMeinPfad") private var pfad = ""
    @State private var drive: DriveSpace?
    @State private var eintraege: [DriveEintrag] = []
    @State private var gewaehlt: [String] = []
    @State private var laedt = true
    @State private var fehler: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if laedt { HStack { ProgressView().controlSize(.small); Text("Lade …").foregroundStyle(.secondary) } }
                    else if eintraege.isEmpty { Text("Dieser Ordner ist leer.").foregroundStyle(.secondary) }
                    ForEach(eintraege) { e in
                        let voll = pfad.isEmpty ? e.name : pfad + "/" + e.name
                        Button {
                            if e.ordner { pfad = voll; Task { await laden() } }
                            else if let i = gewaehlt.firstIndex(of: voll) { gewaehlt.remove(at: i) }
                            else { gewaehlt.append(voll) }
                        } label: {
                            HStack {
                                Image(systemName: e.ordner ? "folder.fill" : "doc")
                                    .foregroundStyle(e.ordner ? Color.accentColor : Color.secondary)
                                Text(e.name).foregroundStyle(.primary)
                                Spacer()
                                if e.ordner { Image(systemName: "chevron.right").foregroundStyle(.tertiary) }
                                else {
                                    Image(systemName: gewaehlt.contains(voll) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(gewaehlt.contains(voll) ? Color.accentColor : Color.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    HStack {
                        Button { pfad = (pfad as NSString).deletingLastPathComponent; Task { await laden() } } label: {
                            Label("Zurück", systemImage: "chevron.left")
                        }
                        .buttonStyle(.borderless)
                        .disabled(pfad.isEmpty)
                        Text("Mein Drive" + (pfad.isEmpty ? "" : " › " + pfad.replacingOccurrences(of: "/", with: " › ")))
                            .lineLimit(1)
                    }
                } footer: {
                    if let fehler { Text(fehler).foregroundStyle(Palette.terrakotta) }
                    else { Text(gewaehlt.isEmpty ? "Dateien antippen zum Auswählen" : "\(gewaehlt.count) Datei(en) ausgewählt") }
                }
            }
            .scrollIndicators(.visible)
            .scrollbalken()
            .navigationTitle("Mein ByCS-Drive")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(gewaehlt.isEmpty ? "Hinzufügen" : "\(gewaehlt.count) hinzufügen") { Task { await uebernehmen() } }
                        .disabled(gewaehlt.isEmpty || laedt)
                }
            }
        }
        .task { await laden() }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 520)
        #endif
    }

    private func laden() async {
        laedt = true
        defer { laedt = false }
        do {
            if drive == nil { drive = try await DriveAPI.persoenlich() }
            guard let drive else { return }
            guard let e = try await DriveAPI.liste(drive, pfad) else {
                if !pfad.isEmpty { pfad = ""; return await laden() }
                eintraege = []; return
            }
            eintraege = e.sorted { ($0.ordner ? 0 : 1, $0.name.lowercased()) < ($1.ordner ? 0 : 1, $1.name.lowercased()) }
            fehler = nil
        } catch { fehler = error.localizedDescription }
    }

    private func uebernehmen() async {
        guard let drive else { return }
        laedt = true
        defer { laedt = false }
        do {
            var neu: [AusteilDatei] = []
            for p in gewaehlt {
                neu.append(AusteilBereich.datei(name: (p as NSString).lastPathComponent, daten: try await DriveAPI.laden(drive, p)))
            }
            fertig(neu)
            dismiss()
        } catch { fehler = error.localizedDescription }
    }
}

// MARK: - Ordnerstruktur

struct OrdnerBereich: View {
    @ObservedObject var m: Austeilen
    @State private var zu: Set<UUID> = []
    @State private var loeschen: [Int]?

    private struct Zeile: Identifiable { let id: UUID; let pfad: [Int]; let tiefe: Int; let kinder: Int }

    private var zeilen: [Zeile] {
        var r: [Zeile] = []
        func rein(_ k: [OrdnerKnoten], _ vor: [Int]) {
            for (i, n) in k.enumerated() {
                r.append(Zeile(id: n.id, pfad: vor + [i], tiefe: vor.count, kinder: n.kinder.count))
                if !zu.contains(n.id) { rein(n.kinder, vor + [i]) }
            }
        }
        rein(m.baum, [])
        return r
    }

    private func name(_ p: [Int]) -> Binding<String> {
        Binding(get: { m.baum.gueltig(p) ? m.baum[pfad: p].name : "" },
                set: { if m.baum.gueltig(p) { m.baum[pfad: p].name = $0 } })
    }

    var body: some View {
        let anzahl = m.schueler().count, ordner = m.baum.pfade().count
        ZweiSpalten {
            Section {
                ForEach(zeilen) { z in
                    HStack(spacing: 10) {
                        Button {
                            if zu.contains(z.id) { zu.remove(z.id) } else { zu.insert(z.id) }
                        } label: {
                            Image(systemName: zu.contains(z.id) ? "chevron.right" : "chevron.down")
                                .font(.caption.weight(.semibold)).frame(width: 14)
                        }
                        .buttonStyle(.borderless)
                        .opacity(z.kinder > 0 ? 1 : 0)
                        .disabled(z.kinder == 0)
                        Button {
                            if m.baum.gueltig(z.pfad), !m.baum[pfad: z.pfad].kinder.isEmpty { loeschen = z.pfad }
                            else if m.baum.gueltig(z.pfad) { m.baum.entferne(pfad: z.pfad) }
                        } label: { Image(systemName: "minus.circle.fill").foregroundStyle(Palette.terrakotta) }
                        .buttonStyle(.borderless)
                        TextField(z.tiefe == 0 ? "Fach" : "Unterordner", text: name(z.pfad))
                            .fontWeight(z.tiefe == 0 ? .semibold : .regular)
                        Button {
                            guard m.baum.gueltig(z.pfad) else { return }
                            zu.remove(z.id)
                            m.baum[pfad: z.pfad].kinder.append(OrdnerKnoten(name: ""))
                        } label: { Image(systemName: "plus.circle.fill").foregroundStyle(Color.accentColor) }
                        .buttonStyle(.borderless)
                        .help("Unterordner anlegen")
                    }
                    .padding(.leading, CGFloat(z.tiefe) * 24)
                }
                Button { m.baum.append(OrdnerKnoten(name: "")) } label: { Label("Fach hinzufügen", systemImage: "plus") }
            } header: {
                Text("Ordnerstruktur")
            } footer: {
                Text("Name antippen zum Ändern · + legt darin einen Unterordner an, beliebig viele Ebenen. Gespeichert wird auf diesem Gerät.")
            }
        } rechts: {
            Section {
                KlassenPicker(m: m)
            } header: {
                Text("Anlegen in")
            } footer: {
                Text("Es werden nur fehlende Ordner ergänzt. Nichts wird gelöscht oder umbenannt. Ordner bei den Schülern löschen: unter „Austeilen“ den Ordner wählen und „bei allen löschen“ tippen.")
            }
            GrosserKnopf(titel: "\(ordner) Ordner bei \(anzahl) Schülern anlegen",
                         aktiv: anzahl > 0 && ordner > 0 && !m.laeuft) { Task { await anlegen() } }
            ErgebnisAbschnitt(m: m)
        }
        .confirmationDialog("Ordner mit Unterordnern aus der Struktur nehmen? Bei den Schülern wird nichts gelöscht (das geht unter „Austeilen“).",
                            isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                            titleVisibility: .visible) {
            Button("Entfernen", role: .destructive) {
                if let p = loeschen, m.baum.gueltig(p) { m.baum.entferne(pfad: p) }
                loeschen = nil
            }
            Button("Abbrechen", role: .cancel) { loeschen = nil }
        }
    }

    private func anlegen() async {
        let sch = m.schueler(), pfade = m.baum.pfade()
        m.neuerLauf()
        defer { m.laeuft = false }
        for (i, s) in sch.enumerated() {
            do {
                var neu = 0
                for p in pfade { neu += try await DriveAPI.ordnerAnlegen(s, p) }
                m.schreibe("\(s.schueler) – " + (neu > 0 ? "\(neu) neu" : "aktuell"), neu > 0 ? .normal : .leise)
            } catch { m.schreibe("\(s.schueler) – \(error.localizedDescription)", .fehler) }
            m.fortschritt = Double(i + 1) / Double(max(sch.count, 1))
        }
        m.schreibe("Fertig", .ok)
    }
}

// MARK: - Schüler-Spaces anlegen

struct SchuelerAnlegenBereich: View {
    @ObservedObject var m: Austeilen
    @State private var klassenName = ""
    @State private var suche = ""
    @State private var treffer: [DrivePerson] = []
    @State private var sucht = false
    @State private var suchFehler: String?
    @State private var gewaehlt: [DrivePerson] = []
    @State private var ordnerMit = true
    @State private var fragen = false
    @State private var gruppeLaedt: String?

    var body: some View {
        ZweiSpalten {
            Section {
                TextField("Name der Klasse", text: $klassenName, prompt: Text("z. B. 9b"))
            } header: {
                Text("Klasse")
            } footer: {
                Text("Jeder Schüler bekommt einen eigenen Space „Klasse – Name“ und darf darin bearbeiten.")
            }
            Section("Schüler suchen") {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Name oder Klassengruppe", text: $suche)
                    if sucht { ProgressView().controlSize(.small) }
                }
                if let suchFehler { Text(suchFehler).foregroundStyle(Palette.terrakotta) }
                else if !suche.trimmingCharacters(in: .whitespaces).isEmpty && !sucht && treffer.isEmpty {
                    Text("Nichts gefunden.").foregroundStyle(.secondary)
                }
                ForEach(treffer) { p in
                    HStack {
                        Image(systemName: p.gruppe ? "person.3.fill" : "person.fill").foregroundStyle(.secondary)
                        Text(p.name)
                        Spacer()
                        if p.gruppe {
                            Button(gruppeLaedt == p.id ? "lade …" : "Alle hinzufügen") { Task { await gruppeDazu(p) } }
                                .buttonStyle(.borderless)
                        } else if gewaehlt.contains(where: { $0.id == p.id }) {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        } else {
                            Button("Hinzufügen") { gewaehlt.append(p) }.buttonStyle(.borderless)
                        }
                    }
                }
            }
        } rechts: {
            Section("Ausgewählt (\(gewaehlt.count))") {
                if gewaehlt.isEmpty { Text("Noch niemand – links suchen und hinzufügen.").foregroundStyle(.secondary) }
                ForEach(gewaehlt) { p in
                    HStack(spacing: 10) {
                        Button { gewaehlt.removeAll { $0.id == p.id } } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(Palette.terrakotta)
                        }
                        .buttonStyle(.borderless)
                        Text(p.name)
                    }
                }
            }
            Section { Toggle("Ordnerstruktur gleich anlegen", isOn: $ordnerMit) }
            GrosserKnopf(titel: gewaehlt.isEmpty ? "Schüler anlegen" : "\(gewaehlt.count) Schüler anlegen",
                         aktiv: !gewaehlt.isEmpty && !Austeilen.sauber(klassenName).isEmpty && !m.laeuft) { fragen = true }
            ErgebnisAbschnitt(m: m)
        }
        .onAppear { if klassenName.isEmpty { klassenName = m.klasse } }
        .task(id: suche) { await suchen() }
        .confirmationDialog("\(gewaehlt.count) Space(s) „\(Austeilen.sauber(klassenName)) – Name“ anlegen? Lehrkräfte vorher aus der Liste entfernen.",
                            isPresented: $fragen, titleVisibility: .visible) {
            Button("Anlegen") { Task { await anlegen() } }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    private func suchen() async {
        let text = suche.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { treffer = []; suchFehler = nil; return }
        try? await Task.sleep(nanoseconds: 350_000_000)
        guard !Task.isCancelled else { return }
        sucht = true
        defer { sucht = false }
        do {
            let r = try await DriveAPI.suche(text)
            guard !Task.isCancelled else { return }
            treffer = r
            suchFehler = nil
        } catch { suchFehler = error.localizedDescription }
    }

    private func gruppeDazu(_ g: DrivePerson) async {
        gruppeLaedt = g.id
        defer { gruppeLaedt = nil }
        do {
            for p in try await DriveAPI.mitglieder(gruppe: g.id) where !gewaehlt.contains(where: { $0.id == p.id }) {
                gewaehlt.append(p)
            }
        } catch { suchFehler = error.localizedDescription }
    }

    private func anlegen() async {
        let k = Austeilen.sauber(klassenName).replacingOccurrences(of: "\\s*–\\s*$", with: "", options: .regularExpression)
        guard !k.isEmpty else { return }
        m.neuerLauf()
        defer { m.laeuft = false }
        let liste = gewaehlt
        for (i, p) in liste.enumerated() {
            let name = k + DriveSpace.trenner + Austeilen.sauber(p.name)
            do {
                var gefunden = m.spaces.first { $0.name == name }
                if gefunden == nil {
                    _ = try await DriveAPI.spaceAnlegen(name)
                    m.spaces = try await DriveAPI.spaces()
                    gefunden = m.spaces.first { $0.name == name }
                }
                guard let space = gefunden else { throw DriveFehler.http(0, "Space nicht gefunden") }
                if ordnerMit { for o in m.baum.pfade() { try await DriveAPI.ordnerAnlegen(space, o) } }
                try await DriveAPI.freigeben(drive: space.id, nutzer: p.id)
                m.schreibe("\(p.name) – angelegt")
            } catch { m.schreibe("\(p.name) – \(error.localizedDescription)", .fehler) }
            m.fortschritt = Double(i + 1) / Double(max(liste.count, 1))
        }
        m.schreibe("Fertig", .ok)
        gewaehlt = []
        m.klasse = k
    }
}

// MARK: - Scrollbalken immer sichtbar (Mac)

extension View {
    /// Am Mac zeigt die Liste den Scrollbalken dauerhaft, auch wenn macOS ihn sonst ausblendet.
    func scrollbalken() -> some View {
        #if os(macOS)
        background(ScrollbalkenHelfer())
        #else
        self
        #endif
    }
}

#if os(macOS)
private struct ScrollbalkenHelfer: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Sucher() }
    func updateNSView(_ nsView: NSView, context: Context) { (nsView as? Sucher)?.setzen() }

    final class Sucher: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            setzen()
        }

        func setzen() {
            DispatchQueue.main.async { [weak self] in
                guard let self, let rahmen = self.superview else { return }
                for s in Self.scrollViews(in: rahmen.superview ?? rahmen) {
                    s.scrollerStyle = .legacy
                    s.autohidesScrollers = false
                    s.hasVerticalScroller = true
                }
            }
        }

        static func scrollViews(in v: NSView) -> [NSScrollView] {
            if let s = v as? NSScrollView { return [s] }
            return v.subviews.flatMap { scrollViews(in: $0) }
        }
    }
}
#endif
