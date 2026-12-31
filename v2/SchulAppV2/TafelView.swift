import SwiftUI
import UniformTypeIdentifiers
import ImageIO
#if os(macOS)
import AppKit
#endif

// MARK: - Sitzung: aktuelles Tafelbild, Stift, Laufzeit der Bausteine

/// Gemeinsamer Zustand für das Modul und die Präsentation (am Mac ein eigenes Fenster).
/// Änderungen landen zuerst hier und werden kurz danach gespeichert, damit Ziehen und Tippen flüssig bleiben.
@MainActor
final class TafelSitzung: ObservableObject {
    static let shared = TafelSitzung()

    /// Was nur während der Stunde gilt und nicht gespeichert wird (wie in V1).
    struct Laufzeit {
        var timerLaeuft = false
        var ende: Date?
        var rest: Double?
        var wuerfel = [6, 6]
        var drehung = 0.0
        var raus: [String] = []
        var gezogen = ""
        var dreht = false
        var aufgabe = ""
        var loesung = ""
        var loesungZeigen = false
        var klangAn = false
        /// Abstimmung: Antworten werden gerade geändert; Reihenfolge der Stimmen für „Stimme zurück“
        var bearbeiten = false
        var stimmen: [Int] = []
    }

    @Published var bild: Tafelbild?
    @Published var zeichnen = false
    @Published var stiftFarbe = TafelFarbe.stifte[0]
    @Published var stiftBreite = 6.0
    @Published var radierer = false
    @Published var aktuell: TafelStrich?
    @Published var laufzeit: [UUID: Laufzeit] = [:]
    @Published var blinken: Set<UUID> = []
    @Published var ziehen = false
    /// „+ Hausaufgabe“ im Baustein „Heute vorzulegen“
    @Published var neueHA: Hausaufgabe?

    weak var store: SyncStore?
    private var speichern: Task<Void, Never>?
    private var uhr: Timer?

    private init() {
        uhr = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.timerPruefen() }
        }
    }

    func laden(_ t: Tafelbild?) {
        guard t?.id != bild?.id else { return }
        jetztSpeichern()
        bild = t
        aktuell = nil
    }

    /// Neuer Stand aus der Sync-Datei (anderes Gerät), solange hier gerade nichts bearbeitet wird.
    func abgleichen(_ t: Tafelbild?) {
        guard let t, let b = bild, t.id == b.id, speichern == nil, !ziehen, aktuell == nil, !t.gleicherInhalt(b) else { return }
        bild = t
    }

    func aendern(_ f: (inout Tafelbild) -> Void) {
        guard var b = bild else { return }
        f(&b)
        bild = b
        speichernBald()
    }

    func baustein(_ id: UUID, _ f: (inout TafelBaustein) -> Void) {
        aendern { t in
            if let i = t.bausteine.firstIndex(where: { $0.id == id }) { f(&t.bausteine[i]) }
        }
    }

    func lauf(_ id: UUID) -> Laufzeit { laufzeit[id] ?? Laufzeit() }
    func lauf(_ id: UUID, _ f: (inout Laufzeit) -> Void) {
        var l = laufzeit[id] ?? Laufzeit()
        f(&l)
        laufzeit[id] = l
    }

    func speichernBald() {
        speichern?.cancel()
        speichern = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            self?.jetztSpeichern()
        }
    }

    func jetztSpeichern() {
        guard speichern != nil else { return }
        speichern?.cancel()
        speichern = nil
        if let b = bild { store?.speichere(b, in: \.tafeln) }
    }

    func entfernen(_ id: UUID) {
        TafelTon.shared.rauschenStoppen(id)
        laufzeit[id] = nil
        if AbstimmungServer.shared.baustein == id { AbstimmungServer.shared.beenden() }
        aendern { $0.bausteine.removeAll { $0.id == id } }
    }

    private func timerPruefen() {
        let jetzt = Date()
        for (id, l) in laufzeit where l.timerLaeuft {
            if let e = l.ende, e <= jetzt {
                lauf(id) { $0.timerLaeuft = false; $0.rest = 0 }
                TafelTon.shared.piep()
                blinken.insert(id)
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.blinken.remove(id) }
            }
        }
    }

    // Zeichnen

    func strichBeginnen(_ p: CGPoint) {
        aktuell = TafelStrich(farbe: stiftFarbe, breite: radierer ? stiftBreite * 4 : stiftBreite,
                              radierer: radierer ? true : nil, punkte: [runden(p.x), runden(p.y), runden(p.x) + 0.1, runden(p.y) + 0.1])
    }

    func strichWeiter(_ p: CGPoint) {
        guard var s = aktuell, s.punkte.count >= 2 else { return }
        let lx = s.punkte[s.punkte.count - 2], ly = s.punkte[s.punkte.count - 1]
        guard hypot(Double(p.x) - lx, Double(p.y) - ly) > 1.5 else { return }
        s.punkte += [runden(p.x), runden(p.y)]
        aktuell = s
    }

    func strichEnde() {
        guard let s = aktuell else { return }
        aktuell = nil
        aendern { $0.striche.append(s) }
    }

    private func runden(_ v: CGFloat) -> Double { (Double(v) * 10).rounded() / 10 }
}

/// Schülerinnen und Schüler für Glücksrad, Gruppen, Dienste … als „Vorname N.“.
struct TafelSchueler: Identifiable, Hashable {
    let id: String
    let name: String
}

extension SyncStore {
    func tafelSchueler(_ klasse: UUID?) -> [TafelSchueler] {
        guard let k = klasse.flatMap({ self.klasse($0) }) else { return [] }
        return k.schuelerSortiert.map {
            TafelSchueler(id: $0.id.uuidString, name: $0.vorname + ($0.nachname.isEmpty ? "" : " " + String($0.nachname.prefix(1)) + "."))
        }
    }
}

// MARK: - Modul

struct TafelView: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @ObservedObject private var s = TafelSitzung.shared
    @AppStorage("v2.tafelSel") private var auswahlID = ""
    @AppStorage("v2.tafelKlasse") private var klasseFilter = ""
    @AppStorage("v2.tafelLeiste") private var leiste = true
    @State private var umbenennen = false
    @State private var neuerName = ""
    @State private var loeschen = false
    @State private var praesentieren = false
    @State private var export: ExportDatei?
    @State private var importieren = false
    @State private var meldung: String?
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif

    private var filterKlasse: UUID? { UUID(uuidString: klasseFilter) }
    /// Stunde, für die die Klasse zuletzt vorgewählt wurde. Wer danach selbst umstellt, behält seine Wahl.
    @AppStorage("v2.tafelStunde") private var tafelStunde = ""

    private var sichtbar: [Tafelbild] {
        store.doc.tafeln.aktiv
            .filter { $0.klasse == nil || filterKlasse == nil || $0.klasse == filterKlasse }
            .sorted { $0.erstellt < $1.erstellt }
    }

    private var aktuellesBild: Tafelbild? {
        sichtbar.first { $0.id.uuidString == auswahlID } ?? sichtbar.first
    }

    var body: some View {
        Group {
            if sichtbar.isEmpty {
                ContentUnavailableView {
                    Label("Noch kein Tafelbild", systemImage: "rectangle.inset.filled.and.person.filled")
                } description: {
                    Text("Ein Tafelbild sammelt Bausteine wie Uhr, Timer, Aufgaben, Glücksrad oder Gruppen. Darauf kannst du auch zeichnen und es im Vollbild zeigen.")
                } actions: {
                    Button("Tafelbild anlegen") { neu() }.buttonStyle(.borderedProminent)
                }
            } else {
                HStack(alignment: .top, spacing: 16) {
                    if leiste {
                        TafelLeiste(sichtbar: sichtbar, auswahlID: $auswahlID, klasseFilter: $klasseFilter,
                                    neu: neu, kopie: kopie, umbenennen: { neuerName = s.bild?.name ?? ""; umbenennen = true },
                                    loeschen: { loeschen = true })
                            .frame(width: 236)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        if let b = s.bild {
                            Text(b.name + (b.klasse.map { " · nur Klasse " + store.klassenName($0) } ?? " · für alle Klassen"))
                                .font(.subheadline).foregroundStyle(.secondary)
                                .padding(.top, 30)
                        }
                        TafelFlaeche(modus: .bearbeiten)
                    }
                }
                .padding()
            }
        }
        .navigationTitle("Tafel")
        .toolbar { werkzeugleiste }
        .onAppear {
            s.store = store
            if let u = store.laufendeStunde(), tafelStunde != u.id {
                tafelStunde = u.id
                if !u.alleKlassen.contains(where: { $0.uuidString == klasseFilter }) { klasseFilter = u.klasse.uuidString }
            }
            s.laden(aktuellesBild)
        }
        .onChange(of: aktuellesBild?.id) { _, _ in s.laden(aktuellesBild) }
        .onChange(of: store.doc.tafeln) { _, _ in s.abgleichen(store.doc.tafeln.first { $0.id == s.bild?.id }) }
        .onDisappear { s.jetztSpeichern(); s.zeichnen = false }
        .alert("Tafelbild benennen", isPresented: $umbenennen) {
            TextField("Name", text: $neuerName)
            Button("Abbrechen", role: .cancel) {}
            Button("Sichern") {
                let n = neuerName.trimmingCharacters(in: .whitespaces)
                if !n.isEmpty { s.aendern { $0.name = n }; s.jetztSpeichern() }
            }
        }
        .confirmationDialog("Tafelbild löschen?", isPresented: $loeschen, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                guard let b = s.bild else { return }
                s.laden(nil)
                store.loesche(b, in: \.tafeln)
                auswahlID = ""
            }
        } message: {
            Text("Das Tafelbild „\(s.bild?.name ?? "")“ wird mit allen Bausteinen und der Zeichnung gelöscht.")
        }
        .fileExporter(isPresented: Binding(get: { export != nil }, set: { if !$0 { export = nil } }),
                      document: export, contentType: export?.typ ?? .png, defaultFilename: export?.name) { _ in export = nil }
        .fileImporter(isPresented: $importieren, allowedContentTypes: [.json]) { r in importiere(r) }
        .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .sheet(item: $s.neueHA) { ha in HausaufgabeBearbeiten(ha: ha, istNeu: true) }
        #if os(iOS)
        .fullScreenCover(isPresented: $praesentieren) { TafelPraesentation() }
        #endif
    }

    @ToolbarContentBuilder
    private var werkzeugleiste: some ToolbarContent {
        ToolbarItem {
            Menu {
                Toggle("Seitenleiste zeigen", isOn: $leiste)
                Divider()
                Menu("Exportieren") {
                    Button("Tafelbild als Bild (PNG)") { exportiere(.png) }
                    Button("Tafelbild als PDF (A4 quer)") { exportiere(.pdf) }
                    Button("Tafelbild-Datei zum Weitergeben") { exportiere(.json) }
                }
                .disabled(s.bild == nil)
                Button("Tafelbild importieren …") { importieren = true }
            } label: { Label("Optionen", systemImage: "ellipsis.circle") }
        }
        ToolbarItem {
            Toggle(isOn: $s.zeichnen) { Label(s.zeichnen ? "Zeichnen beenden" : "Zeichnen", systemImage: "pencil.tip.crop.circle") }
                .disabled(s.bild == nil)
        }
        ToolbarItem {
            Button { praesentierenStarten() } label: { Label("Präsentieren", systemImage: "play.rectangle") }
                .disabled(s.bild == nil)
        }
    }

    private func praesentierenStarten() {
        s.jetztSpeichern()
        #if os(macOS)
        openWindow(id: "tafel")
        #else
        praesentieren = true
        #endif
    }

    private func neu() {
        let erstes = sichtbar.isEmpty
        let t = Tafelbild(name: erstes ? "Tafelbild" : "Neues Tafelbild", klasse: filterKlasse)
        store.speichere(t, in: \.tafeln)
        auswahlID = t.id.uuidString
        s.laden(t)
        if !erstes { neuerName = t.name; umbenennen = true }
    }

    private func kopie() {
        guard var t = s.bild else { return }
        s.jetztSpeichern()
        t.id = UUID()
        t.name += " (Kopie)"
        t.erstellt = Date()
        t.bausteine = t.bausteine.map { var b = $0; b.id = UUID(); return b }
        store.speichere(t, in: \.tafeln)
        auswahlID = t.id.uuidString
    }

    private func importiere(_ r: Result<URL, Error>) {
        guard case .success(let url) = r else { return }
        let zugriff = url.startAccessingSecurityScopedResource()
        defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url), var t = TafelDatei.lesen(d) else {
            meldung = "Die Datei ist kein Tafelbild aus Lehrerpult."
            return
        }
        if let k = t.klasse, store.klasse(k) == nil { t.klasse = nil }
        store.speichere(t, in: \.tafeln)
        auswahlID = t.id.uuidString
        meldung = "Tafelbild „\(t.name)“ importiert."
    }

    private func exportiere(_ typ: UTType) {
        guard let b = s.bild else { return }
        s.jetztSpeichern()
        let datei = "Tafelbild_" + b.name.replacingOccurrences(of: "[^A-Za-z0-9ÄÖÜäöüß]+", with: "_", options: .regularExpression)
        if typ == .json {
            if let d = TafelDatei.daten(b) { export = ExportDatei(daten: d, typ: .json, name: datei + ".json") }
            return
        }
        guard let cg = TafelExport.bild(store: store, abo: abo, copyright: typ == .png) else { meldung = "Das Bild konnte nicht erstellt werden."; return }
        if typ == .png {
            if let d = TafelExport.png(cg) { export = ExportDatei(daten: d, typ: .png, name: datei + ".png") }
        } else if let url = TafelExport.pdf(cg, name: b.name), let d = try? Data(contentsOf: url) {
            export = ExportDatei(daten: d, typ: .pdf, name: datei + ".pdf")
        }
    }
}

// MARK: - Seitenleiste

struct TafelLeiste: View {
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var s = TafelSitzung.shared
    let sichtbar: [Tafelbild]
    @Binding var auswahlID: String
    @Binding var klasseFilter: String
    let neu: () -> Void
    let kopie: () -> Void
    let umbenennen: () -> Void
    let loeschen: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                abschnitt("Klasse")
                Picker("Klasse", selection: $klasseFilter) {
                    Text("Alle Klassen").tag("")
                    ForEach(store.klassen) { Text($0.name).tag($0.id.uuidString) }
                }
                .dropDown(klasseFilter.isEmpty ? "Alle Klassen" : store.klassen.first { $0.id.uuidString == klasseFilter }?.name ?? "Alle Klassen")
                .frame(maxWidth: .infinity, alignment: .leading)
                abschnitt("Tafelbilder")
                Picker("Tafelbild", selection: Binding(get: { s.bild?.id.uuidString ?? "" }, set: { auswahlID = $0 })) {
                    ForEach(sichtbar) { t in
                        Text(t.name + (t.klasse.map { " (" + store.klassenName($0) + ")" } ?? "")).tag(t.id.uuidString)
                    }
                }
                .dropDown(s.bild?.name ?? "")
                .frame(maxWidth: .infinity, alignment: .leading)
                FlussLayout(abstand: 6) {
                    Button("+ Neu", action: neu)
                    Button("Kopie", action: kopie)
                    Button("Umbenennen", action: umbenennen)
                    Button("Löschen", role: .destructive, action: loeschen).disabled(store.doc.tafeln.aktiv.count < 2)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                if let b = s.bild {
                    HStack {
                        Text("Gilt für").font(.callout)
                        Picker("Gilt für", selection: Binding(
                            get: { b.klasse?.uuidString ?? "" },
                            set: { v in
                                let k = UUID(uuidString: v)
                                s.aendern { $0.klasse = k }
                                // Sonst verschwindet das Tafelbild aus der Liste, wenn oben eine andere Klasse gewählt ist.
                                if let k, !klasseFilter.isEmpty { klasseFilter = k.uuidString }
                            })) {
                            Text("alle Klassen").tag("")
                            ForEach(store.klassen) { Text("nur " + $0.name).tag($0.id.uuidString) }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }
                    if b.klasse == nil {
                        Text("Schüler für Glücksrad, Gruppen & Co.: \(UUID(uuidString: klasseFilter).map { store.klassenName($0) } ?? store.klassen.first?.name ?? "–") (oben unter Klasse wählen)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if s.zeichnen { stift }
                abschnitt("Baustein hinzufügen")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(BausteinTyp.allCases) { t in
                        Button { hinzufuegen(t) } label: {
                            VStack(spacing: 4) {
                                Image(systemName: t.symbol).font(.title3).foregroundStyle(Color.accentColor)
                                Text(t.name).font(.caption.weight(.medium)).multilineTextAlignment(.center).lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25), lineWidth: 0.5))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(12)
        }
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.07)))
    }

    private func abschnitt(_ t: String) -> some View {
        Text(t).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase).padding(.top, 4)
    }

    private var stift: some View {
        VStack(alignment: .leading, spacing: 8) {
            abschnitt("Stift")
            HStack(spacing: 8) {
                ForEach(TafelFarbe.stifte, id: \.self) { c in
                    Button { s.stiftFarbe = c; s.radierer = false } label: {
                        Circle().fill(TafelFarbe.color(c)).frame(width: 30, height: 30)
                            .overlay(Circle().stroke(Color.accentColor, lineWidth: !s.radierer && s.stiftFarbe == c ? 3 : 0).padding(-4))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Farbe")
                }
            }
            .padding(.leading, 4)
            Picker("Stärke", selection: $s.stiftBreite) {
                Text("Fein").tag(3.0)
                Text("Mittel").tag(6.0)
                Text("Dick").tag(12.0)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            FlussLayout(abstand: 6) {
                Toggle("Radierer", isOn: $s.radierer).toggleStyle(.button)
                Button("Rückgängig") { s.aendern { _ = $0.striche.popLast() } }.disabled(s.bild?.striche.isEmpty ?? true)
                Button("Alles löschen", role: .destructive) { s.aendern { $0.striche = [] } }.disabled(s.bild?.striche.isEmpty ?? true)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private func hinzufuegen(_ t: BausteinTyp) {
        guard let b = s.bild else { return }
        let g = t.groesse
        let neu = TafelBaustein.neu(t, bei: b.freierPlatz(w: g.width, h: g.height))
        s.aendern { $0.bausteine.append(neu) }
        if t == .kopfrechnen { s.lauf(neu.id) { let a = Kopfrechnen.aufgabe("1x1"); $0.aufgabe = a.0; $0.loesung = a.1 } }
    }
}

/// Einfacher Zeilenumbruch für Knöpfe (wie Flex-Wrap in der Web-App).
struct FlussLayout: Layout {
    var abstand: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let breite = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, zeile: CGFloat = 0, maxX: CGFloat = 0
        for v in subviews {
            let g = v.sizeThatFits(.unspecified)
            if x > 0 && x + g.width > breite { x = 0; y += zeile + abstand; zeile = 0 }
            x += g.width + abstand
            maxX = max(maxX, x - abstand)
            zeile = max(zeile, g.height)
        }
        return CGSize(width: breite.isFinite ? breite : maxX, height: y + zeile)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, zeile: CGFloat = 0
        for v in subviews {
            let g = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + g.width > bounds.maxX { x = bounds.minX; y += zeile + abstand; zeile = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(g))
            x += g.width + abstand
            zeile = max(zeile, g.height)
        }
    }
}

// MARK: - Tafelfläche

enum TafelModus { case bearbeiten, praesentieren, export }

private struct TafelStatischKey: EnvironmentKey { static let defaultValue = false }
private struct TafelSkalaKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }
extension EnvironmentValues {
    /// Faktor Bildschirmpunkte je Tafelpunkt; feste Größen in den Bausteinen werden damit multipliziert.
    var tafelSkala: CGFloat {
        get { self[TafelSkalaKey.self] }
        set { self[TafelSkalaKey.self] = newValue }
    }
}

extension EnvironmentValues {
    /// Beim Export als Bild: Texte statt Eingabefelder.
    var tafelStatisch: Bool {
        get { self[TafelStatischKey.self] }
        set { self[TafelStatischKey.self] = newValue }
    }
}

/// Die Tafel (1280 × 720) passend skaliert, mit Bausteinen und Zeichnung.
struct TafelFlaeche: View {
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var s = TafelSitzung.shared
    @AppStorage("v2.tafelKlasse") private var klasseFilter = ""
    let modus: TafelModus

    private let B = CGFloat(Tafelbild.breite), H = CGFloat(Tafelbild.hoehe)

    /// Klasse für Glücksrad, Gruppen, Heute …: die des Tafelbilds, sonst der Filter, sonst die erste.
    private var klasse: UUID? {
        s.bild?.klasse ?? UUID(uuidString: klasseFilter) ?? store.klassen.first?.id
    }

    var body: some View {
        if modus == .export {
            inhalt(sx: 1, sy: 1).frame(width: B, height: H)
        } else {
            GeometryReader { geo in
                let skala = max(0.1, min(geo.size.width / B, geo.size.height / H))
                // Präsentation füllt immer den ganzen Bildschirm: Breite und Höhe getrennt strecken.
                let sx = modus == .praesentieren ? max(0.1, geo.size.width / B) : skala
                let sy = modus == .praesentieren ? max(0.1, geo.size.height / H) : skala
                // Ohne scaleEffect: alles wird in echten Bildschirmpunkten gezeichnet (Lage × Skala),
                // damit Eingabefelder und Knöpfe in Editor und Präsentation gleich sitzen.
                inhalt(sx: sx, sy: sy)
                    .coordinateSpace(name: "tafelAussen")
                    .frame(width: geo.size.width, height: geo.size.height,
                           alignment: modus == .praesentieren ? .topLeading : .top)
            }
            // Nur im Editor ein festes Seitenverhältnis. In der Präsentation füllt die Tafel das ganze Fenster
            // (aspectRatio mit nil verschob die Fläche sonst um eine halbe Breite nach rechts).
            .modifier(TafelSeitenverhaeltnis(an: modus == .bearbeiten, verhaeltnis: B / H))
        }
    }

    private func inhalt(sx: CGFloat, sy: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Hintergrund(eckig: modus != .bearbeiten, sx: sx, sy: sy)
            if let b = s.bild {
                ForEach(b.bausteine) { bs in
                    BausteinRahmen(b: bs, sx: sx, sy: sy, modus: modus, klasse: klasse)
                }
                ZeichenEbene(striche: b.striche, aktuell: s.aktuell, sx: sx, sy: sy)
                    .frame(width: B * sx, height: H * sy)
                if s.zeichnen && modus != .export {
                    Color.clear
                        .frame(width: B * sx, height: H * sy)
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("tafelAussen"))
                            .onChanged { v in
                                let p = CGPoint(x: v.location.x / sx, y: v.location.y / sy)
                                if s.aktuell == nil { s.strichBeginnen(p) } else { s.strichWeiter(p) }
                            }
                            .onEnded { _ in s.strichEnde() })
                }
            }
        }
        .frame(width: B * sx, height: H * sy, alignment: .topLeading)
        .environment(\.tafelStatisch, modus == .export)
        .environment(\.tafelSkala, min(sx, sy))
    }
}

private struct TafelSeitenverhaeltnis: ViewModifier {
    let an: Bool
    let verhaeltnis: CGFloat
    func body(content: Content) -> some View {
        if an {
            content.aspectRatio(verhaeltnis, contentMode: .fit)
        } else {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct Hintergrund: View {
    let eckig: Bool
    let sx: CGFloat
    let sy: CGFloat
    private var skala: CGFloat { min(sx, sy) }
    var body: some View {
        RoundedRectangle(cornerRadius: eckig ? 0 : 16 * skala)
            .fill(Color(red: 0.97, green: 0.97, blue: 0.96))
            .overlay(
                Canvas { ctx, size in
                    var c = ctx
                    c.scaleBy(x: sx, y: sy)
                    var y: CGFloat = 12
                    while y < size.height / sy {
                        var x: CGFloat = 12
                        while x < size.width / sx {
                            c.fill(Path(ellipseIn: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)), with: .color(.black.opacity(0.12)))
                            x += 24
                        }
                        y += 24
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: eckig ? 0 : 16 * skala))
            .frame(width: CGFloat(Tafelbild.breite) * sx, height: CGFloat(Tafelbild.hoehe) * sy)
    }
}

/// Zeichnung in Tafel-Koordinaten. Der Radierer löscht nur die Zeichnung, nicht die Bausteine.
struct ZeichenEbene: View {
    let striche: [TafelStrich]
    let aktuell: TafelStrich?
    var sx: CGFloat = 1
    var sy: CGFloat = 1

    var body: some View {
        Canvas { ctx0, _ in
            var ctx = ctx0
            ctx.scaleBy(x: sx, y: sy)
            for st in striche + (aktuell.map { [$0] } ?? []) {
                let p = st.punktListe
                guard let p0 = p.first else { continue }
                var path = Path()
                path.move(to: p0)
                for q in p.dropFirst() { path.addLine(to: q) }
                var c = ctx
                if st.radierer == true { c.blendMode = .clear }
                c.stroke(path, with: .color(st.radierer == true ? .black : TafelFarbe.color(st.farbe)),
                         style: StrokeStyle(lineWidth: st.breite, lineCap: .round, lineJoin: .round))
            }
        }
        .compositingGroup()
        .allowsHitTesting(false)
    }
}

// MARK: - Rahmen eines Bausteins: Kopfleiste zum Ziehen, Griff zum Vergrößern

struct BausteinRahmen: View {
    @ObservedObject private var s = TafelSitzung.shared
    let b: TafelBaustein
    let sx: CGFloat
    let sy: CGFloat
    let modus: TafelModus
    private var skala: CGFloat { min(sx, sy) }
    let klasse: UUID?
    @State private var start: TafelBaustein?
    @State private var ueber = false

    private var kopfSichtbar: Bool { modus == .bearbeiten && !s.zeichnen }

    /// Lage und Größe in Bildschirmpunkten (gespeichert wird in Tafel-Koordinaten 1280 × 720).
    private var angezeigt: TafelBaustein {
        var v = b
        let kx = Double(sx), ky = Double(sy)
        v.x *= kx; v.y *= ky; v.w *= kx; v.h *= ky
        return v
    }

    /// Am Mac blass, bis die Maus darüber ist (in V1 erst beim Darüberfahren sichtbar).
    private var kopfDeckkraft: Double {
        #if os(macOS)
        return ueber || start != nil ? 1 : 0.3
        #else
        return 0.9
        #endif
    }

    var body: some View {
        let r = 14 * skala
        BausteinInhalt(b: angezeigt, klasse: klasse)
            .frame(width: angezeigt.w, height: angezeigt.h)
            .background(RoundedRectangle(cornerRadius: r).fill(b.typ == .notiz ? TafelFarbe.color(b.farbe) : Color.white))
            .clipShape(RoundedRectangle(cornerRadius: r))
            .overlay(RoundedRectangle(cornerRadius: r).stroke(Color.black.opacity(0.12), lineWidth: 0.5))
            .overlay(RoundedRectangle(cornerRadius: r).stroke(Color.red, lineWidth: s.blinken.contains(b.id) ? 6 * skala : 0))
            .shadow(color: .black.opacity(start != nil ? 0.18 : 0.07), radius: start != nil ? 15 : 5, y: start != nil ? 6 : 2)
            .allowsHitTesting(!s.zeichnen)
            .overlay(alignment: .top) {
                if kopfSichtbar { kopf.opacity(kopfDeckkraft).offset(y: -36) }
            }
            .overlay(alignment: .bottomTrailing) {
                if kopfSichtbar { griff.opacity(kopfDeckkraft) }
            }
            #if os(macOS)
            .onHover { ueber = $0 }
            #endif
            .offset(x: angezeigt.x, y: angezeigt.y)
            .zIndex(start != nil ? 1 : 0)
    }

    private func raster(_ v: Double) -> Double { (v / 10).rounded() * 10 }

    private var ziehen: some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named("tafelAussen"))
            .onChanged { v in
                if start == nil { start = b; s.ziehen = true }
                guard let st = start else { return }
                let dx = v.translation.width / sx, dy = v.translation.height / sy
                s.baustein(b.id) {
                    $0.x = max(0, min(Tafelbild.breite - $0.w, raster(st.x + dx)))
                    $0.y = max(0, min(Tafelbild.hoehe - 30, raster(st.y + dy)))
                }
            }
            .onEnded { _ in start = nil; s.ziehen = false; s.speichernBald() }
    }

    private var groesse: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("tafelAussen"))
            .onChanged { v in
                if start == nil { start = b; s.ziehen = true }
                guard let st = start else { return }
                let dx = v.translation.width / sx, dy = v.translation.height / sy
                s.baustein(b.id) {
                    $0.w = max(120, min(Tafelbild.breite - $0.x, raster(st.w + dx)))
                    $0.h = max(90, min(Tafelbild.hoehe - $0.y, raster(st.h + dy)))
                }
            }
            .onEnded { _ in start = nil; s.ziehen = false; s.speichernBald() }
    }

    private var kopf: some View {
        HStack(spacing: 6) {
            Text(b.typ.name).font(.system(size: 15, weight: .semibold)).lineLimit(1)
            Spacer(minLength: 4)
            BausteinWerkzeuge(b: b, klasse: klasse)
            Button { s.entfernen(b.id) } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).frame(width: 26, height: 24) }
                .buttonStyle(KopfKnopf())
                .accessibilityLabel("Baustein entfernen")
        }
        .padding(.leading, 10).padding(.trailing, 4)
        .frame(width: max(angezeigt.w, 200), height: 32)
        .foregroundStyle(.white)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.15).opacity(0.92)))
        .contentShape(Rectangle())
        .gesture(ziehen)
    }

    private var griff: some View {
        Canvas { ctx, size in
            for d in [0.55, 0.75] {
                var p = Path()
                p.move(to: CGPoint(x: size.width * d, y: size.height - 4))
                p.addLine(to: CGPoint(x: size.width - 4, y: size.height * d))
                ctx.stroke(p, with: .color(.gray), lineWidth: 2)
            }
        }
        .frame(width: 30, height: 30)
        .contentShape(Rectangle())
        .gesture(groesse)
    }
}

/// Kleine Knöpfe in der dunklen Kopfleiste.
struct KopfKnopf: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 6).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(configuration.isPressed ? 0.3 : 0.15)))
    }
}

// MARK: - Präsentation

struct TafelPraesentation: View {
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var s = TafelSitzung.shared
    #if os(macOS)
    @Environment(\.dismissWindow) private var dismissWindow
    #else
    @Environment(\.dismiss) private var dismiss
    #endif

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(red: 0.97, green: 0.97, blue: 0.96).ignoresSafeArea()
            if s.bild != nil {
                TafelFlaeche(modus: .praesentieren)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
            } else {
                Text("Kein Tafelbild gewählt").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack(spacing: 8) {
                if s.zeichnen {
                    ForEach(TafelFarbe.stifte, id: \.self) { c in
                        Button { s.stiftFarbe = c; s.radierer = false } label: {
                            Circle().fill(TafelFarbe.color(c)).frame(width: 24, height: 24)
                                .overlay(Circle().stroke(.white, lineWidth: !s.radierer && s.stiftFarbe == c ? 3 : 0))
                        }
                        .buttonStyle(.plain)
                    }
                    Button { s.radierer.toggle() } label: { Image(systemName: s.radierer ? "eraser.fill" : "eraser") }
                    Button { s.aendern { _ = $0.striche.popLast() } } label: { Image(systemName: "arrow.uturn.backward") }
                }
                Button { s.zeichnen.toggle() } label: { Image(systemName: s.zeichnen ? "pencil.slash" : "pencil.tip") }
                Button("Präsentation beenden") { beenden() }
            }
            .buttonStyle(.plain)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Capsule().fill(Color(white: 0.15).opacity(0.85)))
            .opacity(0.55)
            .padding(12)
        }
        .onAppear { s.store = store }
        .onDisappear { s.jetztSpeichern() }
        #if os(macOS)
        .onExitCommand { beenden() }
        .task {
            // Fenster gleich im Vollbild zeigen.
            try? await Task.sleep(nanoseconds: 300_000_000)
            if let w = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("tafel") == true }),
               !w.styleMask.contains(.fullScreen) {
                w.toggleFullScreen(nil)
            }
        }
        #endif
    }

    private func beenden() {
        s.zeichnen = false
        s.jetztSpeichern()
        #if os(macOS)
        if let w = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("tafel") == true }) {
            if w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil) }
        }
        dismissWindow(id: "tafel")
        #else
        dismiss()
        #endif
    }
}

// MARK: - Export

struct ExportDatei: FileDocument {
    static var readableContentTypes: [UTType] { [.png, .pdf, .json] }
    var daten: Data
    var typ: UTType
    var name: String

    init(daten: Data, typ: UTType, name: String) { self.daten = daten; self.typ = typ; self.name = name }
    init(configuration: ReadConfiguration) throws {
        daten = configuration.file.regularFileContents ?? Data()
        typ = configuration.contentType
        name = ""
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: daten) }
}

@MainActor
enum TafelExport {
    static func bild(store: SyncStore, abo: KalenderAbo, copyright: Bool = false) -> CGImage? {
        let r = ImageRenderer(content: TafelFlaeche(modus: .export).environmentObject(store).environmentObject(abo)
            .overlay(alignment: .bottomTrailing) {
                if copyright { Text(Copyright.text).font(.system(size: 11)).foregroundStyle(Color.gray).padding(10) }
            })
        r.scale = 2
        return r.cgImage
    }

    static func png(_ cg: CGImage) -> Data? {
        let d = NSMutableData()
        guard let ziel = CGImageDestinationCreateWithData(d as CFMutableData, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(ziel, cg, nil)
        return CGImageDestinationFinalize(ziel) ? d as Data : nil
    }

    static func pdf(_ cg: CGImage, name: String) -> URL? {
        let seite = VStack(alignment: .leading, spacing: 6) {
            Text("Tafelbild: \(name)").font(.system(size: 18, weight: .bold))
            Text((Schulprofil.name.isEmpty ? "" : Schulprofil.name + " · ") + Date().formatted(date: .numeric, time: .omitted))
                .font(.system(size: 10)).foregroundStyle(.secondary)
            Image(decorative: cg, scale: 2).resizable().scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 8)
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white)
        return PDFSchreiber.schreibe("Tafelbild " + name, quer: true, seiten: [AnyView(seite)])
    }
}
