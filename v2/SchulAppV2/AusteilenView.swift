import SwiftUI
import ImageIO
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#else
import UIKit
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
    var daten: Data
    let original: String
    var name: String
    var ext: String
    /// Diese Datei beim Austeilen in PDF umwandeln (nur wirksam, wenn `umwandelbar`).
    var pdf = false
    var istBild: Bool { Austeilen.bildEndungen.contains(ext.lowercased()) }
    var istPDF: Bool { ext.lowercased() == ".pdf" }
    /// Lässt sich auf diesem Gerät in PDF umwandeln (Bilder immer, sonst laut PDFWandler).
    var umwandelbar: Bool { !istPDF && (istBild || PDFWandler.kann(ext)) }
    var wirdPDF: Bool { umwandelbar && pdf }
    /// Name bei den Schülern, noch ohne Nummer.
    var zielName: String {
        let n = Austeilen.sauber(name).precomposedStringWithCanonicalMapping
        return (n.isEmpty ? Austeilen.sauber((original as NSString).deletingPathExtension) : n) + (wirdPDF ? ".pdf" : ext)
    }

    init(dateiname: String, daten: Data) {
        let e = (dateiname as NSString).pathExtension
        self.daten = daten
        original = dateiname
        name = (dateiname as NSString).deletingPathExtension
        ext = e.isEmpty ? "" : "." + e
    }
}

struct LogZeile: Identifiable {
    enum Art { case normal, leise, fehler, ok }
    let id = UUID()
    let text: String
    let art: Art
}

/// Gemeinsamer Zustand der Bereiche Austeilen und Schüler anlegen.
@MainActor
final class Austeilen: ObservableObject {
    /// Ein Zustand für die ganze App: Austeilen und Löschen laufen weiter, wenn man das Modul verlässt
    /// (Wunsch Manu 20.12.), und beim Zurückkommen sieht man Fortschritt und Ergebnis.
    static let gemeinsam = Austeilen()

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
    /// Was gerade läuft, z. B. „Austeilen“ oder „Löschen“ (für die Statusleiste außerhalb des Moduls).
    @Published var laufTitel = ""
    /// Kurz nach dem Ende eines Laufs: Ergebnis in der Statusleiste zeigen.
    @Published var zeigeErgebnis = false
    private let schutz = Hintergrundschutz()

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

    func neuerLauf(_ titel: String = "Austeilen") {
        log = []
        fortschritt = 0
        laeuft = true
        laufTitel = titel
        zeigeErgebnis = false
        schutz.beginnen(titel)
    }

    /// Lauf beenden; das Ergebnis bleibt eine Weile in der Statusleiste stehen.
    func beendeLauf() {
        laeuft = false
        schutz.beenden()
        zeigeErgebnis = true
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(12))
            if self?.laeuft == false { self?.zeigeErgebnis = false }
        }
    }

    func schreibe(_ text: String, _ art: LogZeile.Art = .normal) { log.append(LogZeile(text: text, art: art)) }

    /// Datei oder Ordner bei allen Schülern der Klasse löschen (mit Protokoll im Ergebnis); true, wenn überall ohne Fehler.
    func loeschenBeiAllen(_ pfad: String, _ anzeige: String) async -> Bool {
        let sch = schueler()
        guard !pfad.isEmpty, !sch.isEmpty else { return false }
        neuerLauf("Löschen")
        defer { beendeLauf() }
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
        return fehler == 0
    }

    /// Ordnerinhalt bei allen Schülern gleichzeitig lesen. Fehlt der Ordner, ist die Liste leer;
    /// Schüler, bei denen das Lesen scheitert, stehen nur in `fehler`.
    func listenBeiAllen(_ schueler: [DriveSpace], _ pfad: String) async -> (listen: [String: [DriveEintrag]], fehler: [String: String]) {
        // Bewusst einzelne Tasks statt withTaskGroup: Verschachtelte Task-Gruppen stürzten im Release-Build ab.
        let anfragen = schueler.map { s in (s.id, Task { try await DriveAPI.liste(s, pfad) ?? [] }) }
        var listen: [String: [DriveEintrag]] = [:], fehler: [String: String] = [:]
        for (id, anfrage) in anfragen {
            switch await anfrage.result {
            case let .success(e): listen[id] = e
            case let .failure(f): fehler[id] = f.localizedDescription
            }
        }
        return (listen, fehler)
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

// MARK: - Hintergrund

/// Hält die App wach, solange ausgeteilt oder gelöscht wird: iPad bittet beim Wechsel in eine andere App
/// um Zusatzzeit, der Mac verhindert App Nap.
@MainActor
final class Hintergrundschutz {
    #if os(iOS)
    private var aufgabe: UIBackgroundTaskIdentifier = .invalid
    #else
    private var aktivitaet: NSObjectProtocol?
    #endif

    func beginnen(_ name: String) {
        beenden()
        #if os(iOS)
        aufgabe = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            // Zeit abgelaufen: iOS hält die App an; beim Zurückkommen läuft der Vorgang weiter.
            MainActor.assumeIsolated { self?.beenden() }
        }
        #else
        aktivitaet = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: name)
        #endif
    }

    func beenden() {
        #if os(iOS)
        if aufgabe != .invalid { UIApplication.shared.endBackgroundTask(aufgabe); aufgabe = .invalid }
        #else
        if let a = aktivitaet { ProcessInfo.processInfo.endActivity(a); aktivitaet = nil }
        #endif
    }
}

/// Kleine Leiste unten in anderen Modulen: zeigt, dass im Hintergrund ausgeteilt/gelöscht wird, und danach das Ergebnis.
/// Antippen öffnet das Modul Austeilen.
struct AusteilStatusLeiste: View {
    @ObservedObject private var m = Austeilen.gemeinsam
    let oeffnen: () -> Void

    var body: some View {
        if m.laeuft || m.zeigeErgebnis {
            Button(action: oeffnen) {
                HStack(spacing: 10) {
                    if m.laeuft {
                        ProgressView(value: m.fortschritt ?? 0).frame(width: 80).tint(.accentColor)
                        Text("\(m.laufTitel) läuft im Hintergrund … \(Int(((m.fortschritt ?? 0) * 100).rounded())) %")
                    } else if let z = m.log.last {
                        Image(systemName: z.art == .fehler ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(z.art == .fehler ? Palette.terrakotta : Color.accentColor)
                        Text(z.text).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text("Anzeigen").foregroundStyle(Color.accentColor)
                }
                .font(.callout)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(.bar)
            .overlay(alignment: .top) { Divider() }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

// MARK: - Hauptansicht

struct AusteilenView: View {
    @Environment(\.dismiss) private var dismiss
    // Gemeinsame Modelle statt @StateObject: Ein laufender Vorgang überlebt das Verlassen des Moduls.
    @ObservedObject private var m = Austeilen.gemeinsam
    @ObservedObject private var planer = AusteilPlaner.gemeinsam
    @State private var verwerfen = false
    @Environment(\.imOrt) private var imOrt
    @EnvironmentObject private var store: SyncStore
    @AppStorage("v2.austeilStunde") private var austeilStunde = ""

    /// Einmal je Stunde die Klasse der laufenden Stunde vorwählen. Vorgemerktes und eigene Wahl bleiben.
    private func klasseDerStunde() {
        guard !m.laeuft, !planer.etwasVorgemerkt, let u = store.laufendeStunde(), austeilStunde != u.id else { return }
        let namen = u.alleKlassen.map(store.klassenName)
        guard !namen.contains(m.klasse), let k = namen.first(where: m.klassen.contains) else { return }
        austeilStunde = u.id
        m.klasse = k
    }

    var body: some View {
        NavHuelle {
            SpacesGeladen(m: m) { PlanerBereich(m: m, p: planer) }
            .navigationTitle("Austeilen")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if !imOrt {
                    ToolbarItem(placement: .confirmationAction) {
                        // „Fertig“ heißt hier Austeilen, darum „Schließen“.
                        // Während eines Laufs ohne Rückfrage: Er läuft im Hintergrund weiter.
                        Button("Schließen") { if planer.etwasVorgemerkt && !m.laeuft { verwerfen = true } else { dismiss() } }
                    }
                }
            }
            .alert("Ohne Austeilen schließen?", isPresented: $verwerfen) {
                // Der Planer gehört der ganzen App, darum hier ausdrücklich verwerfen.
                Button("Schließen", role: .destructive) { planer.allesVerwerfen(); dismiss() }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Vorgemerkte Dateien und Ordner gehen verloren. Austeilen kannst du sie mit „Fertig“.")
            }
        }
        // Während eines Laufs die Spaces nicht neu lesen (der Lauf arbeitet mit dem Stand vom Start).
        .task {
            if !m.laeuft || m.spaces.isEmpty { await m.laden() }
            klasseDerStunde()
        }
        #if os(macOS)
        .frame(minWidth: 960, idealWidth: 1120, minHeight: 640, idealHeight: 780)
        #endif
    }
}

/// Schüler-Spaces anlegen, geöffnet aus Einstellungen → ByCS-Drive & Abgleich.
struct SchuelerSpacesView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var m = Austeilen()

    var body: some View {
        NavigationStack {
            SpacesGeladen(m: m) { SchuelerAnlegenBereich(m: m) }
                .navigationTitle("Schüler-Spaces anlegen")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Schließen") { dismiss() }.disabled(m.laeuft) }
                }
        }
        .interactiveDismissDisabled(m.laeuft)
        .task { await m.laden() }
        #if os(macOS)
        .frame(minWidth: 860, idealWidth: 960, minHeight: 560, idealHeight: 680)
        #endif
    }
}

/// Zeigt den Inhalt, sobald die Spaces gelesen sind, sonst Ladeanzeige oder Fehler.
struct SpacesGeladen<Inhalt: View>: View {
    @ObservedObject var m: Austeilen
    @ViewBuilder let inhalt: () -> Inhalt

    var body: some View {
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
            inhalt()
        }
    }
}

/// Zwei Spalten, jede scrollt für sich und zeigt einen Scrollbalken.
struct ZweiSpalten<Links: View, Rechts: View>: View {
    @ViewBuilder var links: Links
    @ViewBuilder var rechts: Rechts

    var body: some View {
        HStack(spacing: 0) {
            Form { links }.formStyle(.grouped).scrollIndicators(.visible).scrollbalken()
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

// MARK: - Mein ByCS-Drive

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
                neu.append(AusteilDatei(dateiname: (p as NSString).lastPathComponent, daten: try await DriveAPI.laden(drive, p)))
            }
            fertig(neu)
            dismiss()
        } catch { fehler = error.localizedDescription }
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
        m.neuerLauf("Schüler anlegen")
        defer { m.beendeLauf() }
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
