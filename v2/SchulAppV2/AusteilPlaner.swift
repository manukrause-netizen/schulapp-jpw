import SwiftUI
import UniformTypeIdentifiers

// Austeilen und Ordner anlegen in einer Ansicht (Wunsch Manu, 19.12.):
// links die Ordner der Klasse, rechts der Inhalt des gewählten Ordners. Neue Ordner und Dateien sind erst
// vorgemerkt; „Fertig“ legt sie bei allen Schülern an. Löschen wirkt sofort bei allen Schülern.

// MARK: - Namen und Nummern

/// Eine vorgemerkte Datei mit dem Namen, den sie bei den Schülern bekommt.
struct AusteilZeile: Identifiable {
    let datei: AusteilDatei
    /// Name ohne Nummer, z. B. „Arbeitsblatt.pdf“.
    let basis: String
    /// Vollständiger Name, z. B. „03 Arbeitsblatt.pdf“.
    let name: String
    /// Bei so vielen Schülern liegt sie schon.
    let schonBei: Int
    var id: UUID { datei.id }
    /// „03“, wenn der Name mit einer vergebenen Nummer beginnt.
    var nummer: String? { name == basis ? nil : String(name.prefix { $0.isNumber }) }

    static func liegtIn(_ namen: [String], _ basis: String) -> Bool {
        namen.contains { $0 == basis || Austeilen.ohneNummer($0) == basis }
    }

    /// Namen für die neuen Dateien eines Ordners: weiter ab der höchsten Nummer, die ein Schüler dort hat.
    /// `listen`: Dateinamen im Ordner, je Schüler eine Liste. Anzeige und Austeilen benutzen dieselbe Rechnung.
    static func planen(_ dateien: [AusteilDatei], listen: [[String]], nummerieren: Bool) -> [AusteilZeile] {
        var hoechste = listen.joined().compactMap { Austeilen.nummer($0) }.max() ?? 0
        let breite = max(2, String(hoechste + dateien.count).count)
        var benutzt = Set<String>()
        return dateien.map { d in
            // Zwei gleichnamige Dateien in einem Lauf: die zweite heißt „… (2)“, damit nichts überschrieben wird.
            var basis = d.zielName, z = 2
            while !benutzt.insert(basis.lowercased()).inserted {
                let n = d.zielName as NSString
                basis = n.deletingPathExtension + " (\(z))" + (n.pathExtension.isEmpty ? "" : "." + n.pathExtension)
                z += 1
            }
            let schon = listen.filter { liegtIn($0, basis) }.count
            // Haben sie schon einige Schüler, bekommen die übrigen denselben Namen.
            if schon > 0, let alt = listen.joined().first(where: { liegtIn([$0], basis) }) {
                return AusteilZeile(datei: d, basis: basis, name: alt, schonBei: schon)
            }
            guard nummerieren else { return AusteilZeile(datei: d, basis: basis, name: basis, schonBei: 0) }
            hoechste += 1
            let nr = String(repeating: "0", count: max(0, breite - String(hoechste).count)) + "\(hoechste)"
            return AusteilZeile(datei: d, basis: basis, name: nr + " " + basis, schonBei: 0)
        }
    }
}

// MARK: - Zustand

/// Vorgemerkte Ordner und Dateien sowie der gelesene Inhalt der Schüler-Spaces.
@MainActor
final class AusteilPlaner: ObservableObject {
    struct OrdnerZeile: Identifiable {
        let pfad: String
        let tiefe: Int
        /// Bei so vielen Schülern vorhanden; 0 = nur vorgemerkt.
        let zahl: Int
        var id: String { pfad }
        var name: String { (pfad as NSString).lastPathComponent }
    }

    @Published var neueOrdner: [String] = []
    /// Vorgemerkte Dateien je Ordnerpfad („“ = oberste Ebene).
    @Published var dateien: [String: [AusteilDatei]] = [:]
    @Published var gewaehlt: String { didSet { UserDefaults.standard.set(gewaehlt, forKey: "v2.austeilZiel") } }
    @Published var offen: Set<String> = []
    /// Gelesener Inhalt: Pfad → Space-ID → Einträge. Fehlt ein Schüler, ließ sich sein Ordner nicht lesen.
    @Published private(set) var inhalt: [String: [String: [DriveEintrag]]] = [:]
    @Published private(set) var lesefehler: [String: String] = [:]
    @Published private(set) var laedt: Set<String> = []
    /// Gerade gelöschte Pfade: bleiben ausgeblendet, bis der Drive die Löschung auch meldet.
    @Published private(set) var geloescht: Set<String> = []

    /// Ein Planer für die ganze App, damit Vorgemerktes und laufendes Austeilen das Verlassen des Moduls überstehen.
    static let gemeinsam = AusteilPlaner()

    init() { gewaehlt = UserDefaults.standard.string(forKey: "v2.austeilZiel") ?? "" }

    static func eltern(_ p: String) -> String { (p as NSString).deletingLastPathComponent }
    static func verbinde(_ p: String, _ n: String) -> String { p.isEmpty ? n : p + "/" + n }
    static func anzeige(_ p: String) -> String { p.isEmpty ? "Oberste Ebene" : p.replacingOccurrences(of: "/", with: " › ") }
    private static func liegtUnter(_ p: String, _ ordner: String) -> Bool { p == ordner || p.hasPrefix(ordner + "/") }

    var dateiZahl: Int { dateien.values.reduce(0) { $0 + $1.count } }
    var etwasVorgemerkt: Bool { !neueOrdner.isEmpty || dateiZahl > 0 }

    // MARK: Anzeige

    private func eintraege(_ pfad: String, ordner: Bool) -> [(name: String, zahl: Int)] {
        var zahl: [String: Int] = [:]
        for e in (inhalt[pfad] ?? [:]).values.joined()
        where e.ordner == ordner && !geloescht.contains(Self.verbinde(pfad, e.name)) { zahl[e.name, default: 0] += 1 }
        return zahl.map { (name: $0.key, zahl: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func ausgeteilt(_ pfad: String) -> [(name: String, zahl: Int)] { eintraege(pfad, ordner: false) }

    func unterordner(_ pfad: String, tiefe: Int = 0) -> [OrdnerZeile] {
        let da = eintraege(pfad, ordner: true)
        let neu = neueOrdner.filter { p in
            Self.eltern(p) == pfad && !da.contains { Self.verbinde(pfad, $0.name) == p }
        }
        return (da.map { OrdnerZeile(pfad: Self.verbinde(pfad, $0.name), tiefe: tiefe, zahl: $0.zahl) }
                + neu.map { OrdnerZeile(pfad: $0, tiefe: tiefe, zahl: 0) })
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Alle sichtbaren Zeilen des Ordnerbaums.
    var baum: [OrdnerZeile] {
        func rein(_ pfad: String, _ tiefe: Int) -> [OrdnerZeile] {
            unterordner(pfad, tiefe: tiefe).flatMap { z in [z] + (offen.contains(z.pfad) ? rein(z.pfad, tiefe + 1) : []) }
        }
        return rein("", 0)
    }

    /// Pfeil zum Aufklappen: solange der Inhalt unbekannt ist oder es Unterordner gibt.
    func aufklappbar(_ z: OrdnerZeile) -> Bool {
        (z.zahl > 0 && inhalt[z.pfad] == nil) || !unterordner(z.pfad).isEmpty
    }

    /// Vorgemerkte Dateien in diesem Ordner und seinen Unterordnern.
    func vorgemerkt(unter pfad: String) -> Int {
        dateien.filter { Self.liegtUnter($0.key, pfad) }.values.reduce(0) { $0 + $1.count }
    }

    private func dateinamen(_ liste: [DriveEintrag], _ pfad: String) -> [String] {
        liste.filter { !$0.ordner && !geloescht.contains(Self.verbinde(pfad, $0.name)) }.map(\.name)
    }

    func zeilen(_ pfad: String, nummerieren: Bool) -> [AusteilZeile] {
        AusteilZeile.planen(dateien[pfad] ?? [], listen: (inhalt[pfad] ?? [:]).values.map { dateinamen($0, pfad) },
                            nummerieren: nummerieren)
    }

    // MARK: Lesen

    func lade(_ pfad: String, _ m: Austeilen) async {
        let sch = m.schueler(), klasse = m.klasse
        guard !sch.isEmpty else { inhalt[pfad] = [:]; return }
        laedt.insert(pfad)
        defer { laedt.remove(pfad) }
        let (listen, fehler) = await m.listenBeiAllen(sch, pfad)
        guard !Task.isCancelled, klasse == m.klasse else { return }
        inhalt[pfad] = listen
        lesefehler[pfad] = fehler.isEmpty ? nil
            : "Bei \(fehler.count) von \(sch.count) Schülern nicht lesbar: \(fehler.values.first ?? "")"
    }

    private func ladeFallsNoetig(_ pfad: String, _ m: Austeilen) async {
        if inhalt[pfad] == nil { await lade(pfad, m) }
    }

    /// Alles Sichtbare frisch lesen (Klassenwechsel, Rückkehr in die App, nach dem Austeilen).
    func neuLaden(_ m: Austeilen, klasseGewechselt: Bool = false) async {
        if klasseGewechselt { inhalt = [:]; lesefehler = [:]; geloescht = [] }
        // Bis zum gewählten Ordner aufklappen.
        var p = gewaehlt
        while !p.isEmpty { p = Self.eltern(p); if !p.isEmpty { offen.insert(p) } }
        let pfade = Set([""]).union(offen).union([gewaehlt])
        inhalt = inhalt.filter { pfade.contains($0.key) }
        let klasse = m.klasse
        let lesen = pfade.map { p in Task { await lade(p, m) } }
        for l in lesen { await l.value }
        guard !Task.isCancelled, klasse == m.klasse else { return }
        auswahlPruefen()
    }

    /// Gibt es den gewählten Ordner nicht (mehr), zur obersten Ebene. Nicht lesbar zählt nicht als „gibt es nicht“.
    private func auswahlPruefen() {
        var p = gewaehlt
        while !p.isEmpty {
            let e = Self.eltern(p)
            if inhalt[e] != nil, lesefehler[e] == nil, !unterordner(e).contains(where: { $0.pfad == p }) {
                gewaehlt = e
            }
            p = e
        }
    }

    func waehle(_ pfad: String, _ m: Austeilen) {
        gewaehlt = pfad
        if !pfad.isEmpty { offen.insert(pfad) }
        Task { await lade(pfad, m) }
    }

    func klappe(_ pfad: String, _ m: Austeilen) {
        if offen.contains(pfad) { offen.remove(pfad) } else {
            offen.insert(pfad)
            Task { await ladeFallsNoetig(pfad, m) }
        }
    }

    // MARK: Vormerken

    /// Neuen Ordner vormerken; gibt eine Meldung zurück, wenn der Name nicht geht.
    func ordnerVormerken(_ name: String, in eltern: String) -> String? {
        let n = Austeilen.sauber(name).precomposedStringWithCanonicalMapping
        if n.isEmpty { return nil }
        if n.hasPrefix(".") { return "Ein Ordnername darf nicht mit einem Punkt beginnen." }
        let p = Self.verbinde(eltern, n)
        if !unterordner(eltern).contains(where: { $0.pfad.caseInsensitiveCompare(p) == .orderedSame }) { neueOrdner.append(p) }
        if !eltern.isEmpty { offen.insert(eltern) }
        gewaehlt = unterordner(eltern).first { $0.pfad.caseInsensitiveCompare(p) == .orderedSame }?.pfad ?? p
        return nil
    }

    /// Ordner aus der Vorlage vormerken, die mindestens einem Schüler fehlen. Gibt ihre Zahl zurück.
    func vorlageEinfuegen(_ m: Austeilen) async -> Int {
        let anzahl = m.schueler().count, klasse = m.klasse
        var neu = 0
        for p in m.baum.pfade() where !p.split(separator: "/").contains(where: { $0.hasPrefix(".") }) {
            let e = Self.eltern(p)
            let elternNeu = !e.isEmpty && !unterordner(Self.eltern(e)).contains { $0.pfad == e && $0.zahl > 0 }
            if !elternNeu { await ladeFallsNoetig(e, m) }
            guard klasse == m.klasse else { return neu }
            let da = unterordner(e).first { $0.pfad == p }?.zahl ?? 0
            if da < anzahl, !neueOrdner.contains(p) {
                neueOrdner.append(p)
                neu += 1
                if !e.isEmpty { offen.insert(e) }
            }
        }
        return neu
    }

    /// Vorgemerkten Ordner samt Unterordnern und Dateien darin verwerfen (bei den Schülern passiert nichts).
    func verwerfen(ordner: String) {
        neueOrdner.removeAll { Self.liegtUnter($0, ordner) }
        dateien = dateien.filter { !Self.liegtUnter($0.key, ordner) }
        offen = offen.filter { !Self.liegtUnter($0, ordner) }
        if Self.liegtUnter(gewaehlt, ordner) { gewaehlt = Self.eltern(ordner) }
    }

    func verwerfen(datei id: UUID, in pfad: String) {
        dateien[pfad]?.removeAll { $0.id == id }
        if dateien[pfad]?.isEmpty == true { dateien[pfad] = nil }
    }

    func allesVerwerfen() {
        neueOrdner = []
        dateien = [:]
        auswahlPruefen()
    }

    // MARK: Löschen

    /// Ausgeteilte Datei oder Ordner bei allen Schülern löschen und aus der Ansicht nehmen.
    func loeschen(_ pfad: String, ordner: Bool, _ m: Austeilen) async {
        let klasse = m.klasse
        let sauber = await m.loeschenBeiAllen(pfad, Self.anzeige(pfad))
        guard klasse == m.klasse else { return }
        let e = Self.eltern(pfad)
        if sauber {
            geloescht.insert(pfad)
            if ordner {
                verwerfen(ordner: pfad)
                inhalt = inhalt.filter { !Self.liegtUnter($0.key, pfad) }
            }
        }
        // Der Drive meldet Löschungen manchmal erst mit kurzer Verzögerung: nachlesen, bis es stimmt.
        for _ in 0..<5 {
            await lade(e, m)
            guard klasse == m.klasse else { return }
            let nochDa = (inhalt[e] ?? [:]).values.joined().contains { Self.verbinde(e, $0.name) == pfad }
            if !sauber || !nochDa { break }
            try? await Task.sleep(for: .seconds(2))
        }
        geloescht.remove(pfad)
    }

    // MARK: Austeilen

    /// „Fertig“: vorgemerkte Ordner anlegen und Dateien austeilen.
    func austeilen(_ m: Austeilen, nummerieren: Bool) async {
        let sch = m.schueler()
        guard !sch.isEmpty, etwasVorgemerkt, !m.laeuft else { return }
        m.neuerLauf("Austeilen")
        defer { m.beendeLauf() }

        let ordner = neueOrdner.sorted { $0.split(separator: "/").count < $1.split(separator: "/").count }
        var bestand: [String: [String: [String]]] = [:]
        var plaene: [(pfad: String, zeilen: [AusteilZeile])] = []
        for pfad in dateien.keys.sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) {
            let (listen, _) = await m.listenBeiAllen(sch, pfad)
            let namen = listen.mapValues { dateinamen($0, pfad) }
            bestand[pfad] = namen
            func plan() -> [AusteilZeile] {
                AusteilZeile.planen(dateien[pfad] ?? [], listen: Array(namen.values), nummerieren: nummerieren)
            }
            for z in plan() where z.schonBei < sch.count && z.datei.wirdPDF {
                await inPDF(z.datei, in: pfad, m)
            }
            plaene.append((pfad, plan()))
        }

        var fehler = 0
        for (i, s) in sch.enumerated() {
            var neu = 0, n = 0, unlesbar = false
            do {
                for o in ordner { neu += try await DriveAPI.ordnerAnlegen(s, o) }
                for (pfad, zeilen) in plaene {
                    // Nicht lesbar → nichts schreiben, sonst könnte eine bearbeitete Datei überschrieben werden.
                    guard let da = bestand[pfad]?[s.id] else { unlesbar = true; continue }
                    let offeneZeilen = zeilen.filter { !AusteilZeile.liegtIn(da, $0.basis) && !da.contains($0.name) }
                    if !pfad.isEmpty, !offeneZeilen.isEmpty { neu += try await DriveAPI.ordnerAnlegen(s, pfad) }
                    for z in offeneZeilen {
                        _ = try await DriveAPI.speichern(s, Self.verbinde(pfad, z.name), z.datei.daten,
                                                         typ: Austeilen.mime(z.name))
                        n += 1
                    }
                }
                if unlesbar { throw DriveFehler.http(0, "Ordner ließ sich nicht lesen, dort nichts ausgeteilt") }
                let teile = [neu > 0 ? "\(neu) Ordner" : nil, n > 0 ? "\(n) Datei(en)" : nil].compactMap { $0 }
                m.schreibe("\(s.schueler) – " + (teile.isEmpty ? "schon vorhanden" : teile.joined(separator: ", ")),
                           teile.isEmpty ? .leise : .normal)
            } catch {
                m.schreibe("\(s.schueler) – \(error.localizedDescription)", .fehler)
                fehler += 1
            }
            m.fortschritt = Double(i + 1) / Double(sch.count)
        }

        if fehler == 0 {
            neueOrdner = []
            dateien = [:]
            m.schreibe("Fertig – bei \(sch.count) Schülern ausgeteilt", .ok)
        } else {
            // Vorgemerktes bleibt stehen: „Fertig“ noch einmal ergänzt nur, was fehlt.
            m.schreibe("Bei \(fehler) Schüler(n) unvollständig. Noch einmal „Fertig“ ergänzt nur, was fehlt.", .fehler)
        }
        await neuLaden(m)
    }

    /// Wandelt eine vorgemerkte Datei um. Klappt es nicht, wird das Original ausgeteilt.
    private func inPDF(_ d: AusteilDatei, in pfad: String, _ m: Austeilen) async {
        m.schreibe("Wandle „\(d.original)“ in PDF um …", .leise)
        var neu = d
        neu.pdf = false
        do {
            neu.daten = d.istBild ? try Austeilen.bildAlsPDF(d.daten) : try await PDFWandler.pdf(d.daten, endung: d.ext)
            neu.ext = ".pdf"
        } catch {
            m.schreibe("Hinweis: „\(d.original)“ – \(error.localizedDescription), wird unverändert ausgeteilt")
        }
        if let i = dateien[pfad]?.firstIndex(where: { $0.id == d.id }) { dateien[pfad]?[i] = neu }
    }
}

// MARK: - Ansicht

struct PlanerBereich: View {
    @ObservedObject var m: Austeilen
    @ObservedObject var p: AusteilPlaner
    @AppStorage("v2.austeilNummer") private var nummerieren = true
    /// Voreinstellung für neue Dateien = zuletzt gewählte Einstellung, getrennt für Bilder und andere Formate.
    @AppStorage("v2.austeilPDF") private var bilderPDF = true
    @AppStorage("v2.austeilAllesPDF") private var anderePDF = false
    @Environment(\.scenePhase) private var phase

    private struct Loeschziel { let pfad: String; let ordner: Bool }

    @State private var waehlen = false
    @State private var meinDrive = false
    @State private var vorlage = false
    @State private var ergebnis = false
    @State private var loeschziel: Loeschziel?
    @State private var neuerOrdnerIn: String?
    @State private var ordnerName = ""
    @State private var ueberZone = false
    @State private var ueberOrdner: String?
    @State private var meldung: String?
    @State private var letzteKlasse: String?
    @State private var umbenennen: UUID?
    @FocusState private var fokus: UUID?

    private var anzahl: Int { m.schueler().count }
    private var zeilen: [AusteilZeile] { p.zeilen(p.gewaehlt, nummerieren: nummerieren) }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { g in
                // Schmales Fenster (iPad geteilt): Ordner oben, Dateien darunter.
                let schmal = g.size.width < 620
                let layout = schmal ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
                layout {
                    ordnerSpalte
                        .frame(width: schmal ? nil : min(400, g.size.width * 0.43),
                               height: schmal ? g.size.height * 0.42 : nil)
                    Divider()
                    dateiSpalte.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .disabled(m.laeuft)
            Divider()
            fussleiste
        }
        .task(id: m.klasse) {
            await p.neuLaden(m, klasseGewechselt: letzteKlasse != m.klasse)
            letzteKlasse = m.klasse
        }
        .onChange(of: phase) { _, neu in
            if neu == .active, !m.laeuft { Task { await p.neuLaden(m) } }
        }
        .onChange(of: fokus) { _, f in if f == nil { umbenennen = nil } }
        .fileImporter(isPresented: $waehlen, allowedContentTypes: [.item], allowsMultipleSelection: true) { r in
            if case let .success(urls) = r { hinzufuegen(urls, in: p.gewaehlt) }
        }
        .sheet(isPresented: $meinDrive) { MeinDriveAuswahl { aufnehmen($0, in: p.gewaehlt) } }
        .sheet(isPresented: $vorlage) { VorlageEditor(m: m) }
        .alert("Neuer Ordner in „\(AusteilPlaner.anzeige(neuerOrdnerIn ?? ""))“",
               isPresented: Binding(get: { neuerOrdnerIn != nil }, set: { if !$0 { neuerOrdnerIn = nil } })) {
            TextField("Name", text: $ordnerName)
            Button("Hinzufügen") {
                if let e = neuerOrdnerIn { meldung = p.ordnerVormerken(ordnerName, in: e) }
                neuerOrdnerIn = nil
            }
            Button("Abbrechen", role: .cancel) { neuerOrdnerIn = nil }
        } message: {
            Text("Angelegt wird er bei allen Schülern, sobald du auf „Fertig“ tippst.")
        }
        .alert("Hinweis", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK") { meldung = nil }
        } message: { Text(meldung ?? "") }
        .alert(loeschTitel, isPresented: Binding(get: { loeschziel != nil }, set: { if !$0 { loeschziel = nil } }),
               presenting: loeschziel) { z in
            Button("Bei allen löschen", role: .destructive) { Task { await p.loeschen(z.pfad, ordner: z.ordner, m) } }
            Button("Abbrechen", role: .cancel) {}
        } message: { z in
            Text(z.ordner
                 ? "Gelöscht wird der Ordner samt allen Dateien und Unterordnern darin, auch die Arbeiten der Schüler."
                 : "Die Datei verschwindet aus allen Schüler-Spaces, auch wenn ein Kind schon darin gearbeitet hat.")
        }
    }

    private var loeschTitel: String {
        guard let z = loeschziel else { return "" }
        return (z.ordner ? "Ordner " : "") + "„\((z.pfad as NSString).lastPathComponent)“ bei allen \(anzahl) Schülern der \(m.klasse) löschen?"
    }

    // MARK: Ordner

    private var ordnerSpalte: some View {
        List {
            Section { KlassenPicker(m: m) }
            Section {
                ordnerZeile("", name: "Oberste Ebene", tiefe: 0, zeile: nil)
                ForEach(p.baum) { z in ordnerZeile(z.pfad, name: z.name, tiefe: z.tiefe, zeile: z) }
                Button { ordnerAnlegen(in: "") } label: { Label("Neuer Ordner …", systemImage: "folder.badge.plus") }
                    .buttonStyle(.borderless)
                    .disabled(anzahl == 0)
                Menu {
                    Button("Fehlende Ordner einfügen", systemImage: "text.badge.plus") {
                        Task {
                            let n = await p.vorlageEinfuegen(m)
                            meldung = n == 0 ? "Alle Ordner der Vorlage sind schon da oder vorgemerkt."
                                : "\(n) Ordner vorgemerkt. Angelegt werden sie mit „Fertig“."
                        }
                    }
                    .disabled(anzahl == 0)
                    Button("Vorlage bearbeiten …", systemImage: "wrench.and.screwdriver") { vorlage = true }
                } label: { Label("Vorlage", systemImage: "list.bullet.indent") }
                .menuStyle(.borderlessButton)
            } header: {
                HStack {
                    Text("Ordner")
                    Spacer()
                    if !p.laedt.isEmpty { ProgressView().controlSize(.small) } else {
                        Button { Task { await p.neuLaden(m) } } label: { Image(systemName: "arrow.clockwise") }
                            .buttonStyle(.borderless)
                            .help("Ordner und Dateien neu aus dem ByCS-Drive laden")
                            .accessibilityLabel("Neu laden")
                    }
                }
            } footer: {
                if let f = p.lesefehler[""] { Text(f).foregroundStyle(Palette.terrakotta) }
            }
        }
        .scrollbalken()
    }

    private func ordnerZeile(_ pfad: String, name: String, tiefe: Int, zeile: AusteilPlaner.OrdnerZeile?) -> some View {
        let aktiv = p.gewaehlt == pfad
        let neu = zeile?.zahl == 0
        let dateien = p.dateien[pfad]?.count ?? 0
        return HStack(spacing: 4) {
            if let z = zeile {
                Button { p.klappe(pfad, m) } label: {
                    Image(systemName: p.offen.contains(pfad) ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold)).frame(width: 16, height: 30).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .opacity(p.aufklappbar(z) ? 1 : 0)
                .disabled(!p.aufklappbar(z))
                .accessibilityLabel(p.offen.contains(pfad) ? "Zuklappen" : "Aufklappen")
            }
            Button { p.waehle(pfad, m) } label: {
                HStack(spacing: 8) {
                    Image(systemName: zeile == nil ? "tray.full" : neu ? "folder.badge.plus" : "folder.fill")
                        .foregroundStyle(Color.accentColor)
                    Text(name).fontWeight(aktiv ? .semibold : .regular).italic(neu).lineLimit(2)
                    Spacer(minLength: 4)
                    if neu { marke("neu") }
                    else if let z = zeile, z.zahl < anzahl {
                        Text("\(z.zahl) von \(anzahl)").font(.caption).foregroundStyle(Palette.kupfer)
                    }
                    if dateien > 0 { marke("+\(dateien)") }
                }
                .frame(minHeight: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if aktiv, zeile != nil {
                Button { ordnerAnlegen(in: pfad) } label: { Image(systemName: "plus.circle.fill").frame(width: 28, height: 28) }
                    .buttonStyle(.borderless)
                    .help("Unterordner anlegen")
                    .accessibilityLabel("Unterordner anlegen")
                Button { ordnerWeg(pfad, neu: neu) } label: {
                    Image(systemName: neu ? "minus.circle.fill" : "trash")
                        .foregroundStyle(Palette.terrakotta).frame(width: 28, height: 28)
                }
                .buttonStyle(.borderless)
                .help(neu ? "Nicht anlegen" : "Bei allen Schülern löschen")
                .accessibilityLabel(neu ? "Nicht anlegen" : "Bei allen Schülern löschen")
            }
        }
        .padding(.leading, CGFloat(tiefe) * 18)
        .listRowBackground(ueberOrdner == pfad ? Color.accentColor.opacity(0.25)
                           : aktiv ? Color.accentColor.opacity(0.12) : nil)
        .dropDestination(for: URL.self) { urls, _ in
            p.waehle(pfad, m)
            hinzufuegen(urls, in: pfad)
            return !urls.isEmpty
        } isTargeted: { an in
            if an { ueberOrdner = pfad } else if ueberOrdner == pfad { ueberOrdner = nil }
        }
        .contextMenu {
            Button(pfad.isEmpty ? "Neuer Ordner …" : "Unterordner anlegen …", systemImage: "folder.badge.plus") { ordnerAnlegen(in: pfad) }
            if zeile != nil {
                Button(neu ? "Nicht anlegen" : "Bei allen Schülern löschen …", systemImage: "trash", role: .destructive) {
                    ordnerWeg(pfad, neu: neu)
                }
            }
        }
    }

    private func marke(_ text: String) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(Color.accentColor)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Capsule().fill(Color.accentColor.opacity(0.14)))
            .fixedSize()
    }

    private func ordnerAnlegen(in pfad: String) { ordnerName = ""; neuerOrdnerIn = pfad }

    private func ordnerWeg(_ pfad: String, neu: Bool) {
        if neu { p.verwerfen(ordner: pfad) } else { loeschziel = Loeschziel(pfad: pfad, ordner: true) }
    }

    // MARK: Dateien

    private var dateiSpalte: some View {
        let schon = p.ausgeteilt(p.gewaehlt), neu = zeilen
        return VStack(spacing: 0) {
            ScrollViewReader { leser in
                List {
                    Section {
                        if p.laedt.contains(p.gewaehlt) && p.inhalt[p.gewaehlt] == nil {
                            HStack { ProgressView().controlSize(.small); Text("Lade …").foregroundStyle(.secondary) }
                        } else if anzahl == 0 {
                            Text(m.klassen.isEmpty
                                 ? "Noch keine Schüler-Spaces. Du legst sie in den Einstellungen unter „ByCS-Drive & Abgleich“ an."
                                 : "Keine Schüler in dieser Klasse.").foregroundStyle(.secondary)
                        } else if schon.isEmpty {
                            Text("Noch nichts ausgeteilt.").foregroundStyle(.secondary)
                        }
                        ForEach(schon, id: \.name) { ausgeteiltZeile($0.name, $0.zahl) }
                            .dropDestination(for: URL.self) { urls, _ in hinzufuegen(urls, in: p.gewaehlt) }
                    } header: {
                        Text("Schon in " + AusteilPlaner.anzeige(p.gewaehlt))
                    } footer: {
                        if let f = p.lesefehler[p.gewaehlt] { Text(f).foregroundStyle(Palette.terrakotta) }
                    }
                    if !neu.isEmpty {
                        Section {
                            ForEach(neu) { neueZeile($0).id($0.id) }
                                .onMove { von, nach in p.dateien[p.gewaehlt]?.move(fromOffsets: von, toOffset: nach) }
                                // Zwischen die Zeilen gezogen: an dieser Stelle einfügen.
                                .dropDestination(for: URL.self) { urls, stelle in hinzufuegen(urls, in: p.gewaehlt, an: stelle) }
                        } header: {
                            Text("Neu – wird mit „Fertig“ ausgeteilt (\(neu.count))")
                        } footer: {
                            Text(hinweis).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                #if os(iOS)
                .environment(\.editMode, .constant(neu.count > 1 ? .active : .inactive))
                #endif
                .scrollbalken()
                .onChange(of: p.dateien[p.gewaehlt]?.last?.id) { _, id in
                    if let id { withAnimation { leser.scrollTo(id, anchor: .bottom) } }
                }
            }
            ablage
        }
        .dropDestination(for: URL.self) { urls, _ in hinzufuegen(urls, in: p.gewaehlt); return !urls.isEmpty }
            isTargeted: { ueberZone = $0 }
    }

    private var hinweis: String {
        #if os(macOS)
        // Am Mac ist die Fußzeile einzeilig.
        return zeilen.count > 1 ? "Ziehen ändert die Reihenfolge" + (nummerieren ? " und die Nummern. " : ". ") + "Name anklicken zum Ändern."
            : "Name anklicken zum Ändern."
        #else
        return (zeilen.count > 1 ? "Reihenfolge ändern: am Griff rechts ziehen." + (nummerieren ? " Die Nummern passen sich an. " : " ") : "")
            + "Namen antippen zum Ändern. „PDF“ antippen: Datei beim Austeilen umwandeln."
        #endif
    }

    private func ausgeteiltZeile(_ name: String, _ zahl: Int) -> some View {
        HStack {
            Image(systemName: "doc").foregroundStyle(.secondary)
            Text(name).lineLimit(1).truncationMode(.middle)
            Spacer()
            Text(zahl >= anzahl ? "bei allen" : "\(zahl) von \(anzahl)")
                .foregroundStyle(zahl >= anzahl ? Color.secondary : Palette.kupfer)
            Button { loeschziel = Loeschziel(pfad: AusteilPlaner.verbinde(p.gewaehlt, name), ordner: false) } label: {
                Image(systemName: "trash").foregroundStyle(Palette.terrakotta).frame(width: 32, height: 30)
            }
            .buttonStyle(.borderless)
            .help("Bei allen Schülern löschen")
            .accessibilityLabel("\(name) bei allen Schülern löschen")
        }
        .contextMenu {
            Button("Bei allen Schülern löschen …", systemImage: "trash", role: .destructive) {
                loeschziel = Loeschziel(pfad: AusteilPlaner.verbinde(p.gewaehlt, name), ordner: false)
            }
        }
    }

    private func neueZeile(_ z: AusteilZeile) -> some View {
        let d = z.datei
        return HStack(spacing: 10) {
            Button { p.verwerfen(datei: d.id, in: p.gewaehlt) } label: {
                Image(systemName: "minus.circle.fill").foregroundStyle(Palette.terrakotta).frame(width: 28, height: 30)
            }
            .buttonStyle(.borderless)
            .help("Nicht austeilen")
            .accessibilityLabel("\(d.name) nicht austeilen")
            if let n = z.nummer {
                // Solange der Ordner noch gelesen wird, steht die Nummer nicht fest.
                Text(p.laedt.contains(p.gewaehlt) && p.inhalt[p.gewaehlt] == nil ? "··" : n)
                    .monospacedDigit().fontWeight(.semibold)
            }
            // Textfeld nur beim Umbenennen: Sonst landet eine hierher gezogene Datei als Text im Namen.
            if umbenennen == d.id {
                TextField((d.original as NSString).deletingPathExtension, text: name(d.id))
                    .focused($fokus, equals: d.id)
                    .onAppear { fokus = d.id }
                    .onSubmit { umbenennen = nil }
            } else {
                Text(d.name.isEmpty ? (d.original as NSString).deletingPathExtension : d.name)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { umbenennen = d.id }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint("Namen ändern")
            }
            Text(d.wirdPDF ? ".pdf" : d.ext).foregroundStyle(d.wirdPDF ? Color.accentColor : .secondary)
            if d.umwandelbar {
                Button { pdfUmschalten(d) } label: {
                    // Kein Label: Listen zeigen davon in der Zeile nur das Symbol.
                    HStack(spacing: 5) { Image(systemName: d.pdf ? "checkmark.circle.fill" : "circle"); Text("PDF") }
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(d.pdf ? Color.accentColor : Color.secondary)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().fill(d.pdf ? Color.accentColor.opacity(0.14) : Color.secondary.opacity(0.1)))
                        .contentShape(Capsule())
                        .fixedSize()
                }
                .buttonStyle(.borderless)
                .help(d.pdf ? "Wird als PDF ausgeteilt" : "Wird im Original ausgeteilt")
                .accessibilityLabel("In PDF umwandeln")
                .accessibilityValue(d.pdf ? "ein" : "aus")
            }
            if z.schonBei > 0 {
                marke(z.schonBei >= anzahl ? "schon da" : "schon bei \(z.schonBei)")
                    .help("Wird bei diesen Schülern übersprungen")
            }
            #if os(macOS)
            Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
            #endif
        }
        .contextMenu {
            Button("Namen ändern", systemImage: "wrench.and.screwdriver") { umbenennen = d.id }
            Button("Nach oben", systemImage: "arrow.up") { verschieben(d.id, um: -1) }
                .disabled(zeilen.first?.id == d.id)
            Button("Nach unten", systemImage: "arrow.down") { verschieben(d.id, um: 1) }
                .disabled(zeilen.last?.id == d.id)
            if d.umwandelbar {
                Button(d.pdf ? "Original austeilen" : "In PDF umwandeln", systemImage: "doc.richtext") { pdfUmschalten(d) }
            }
            Button("Nicht austeilen", systemImage: "minus.circle", role: .destructive) { p.verwerfen(datei: d.id, in: p.gewaehlt) }
        }
    }

    private func name(_ id: UUID) -> Binding<String> {
        Binding(get: { p.dateien[p.gewaehlt]?.first { $0.id == id }?.name ?? "" },
                set: { neu in aendere(id) { $0.name = neu } })
    }

    private func aendere(_ id: UUID, _ tu: (inout AusteilDatei) -> Void) {
        guard let i = p.dateien[p.gewaehlt]?.firstIndex(where: { $0.id == id }) else { return }
        tu(&p.dateien[p.gewaehlt]![i])
    }

    private func pdfUmschalten(_ d: AusteilDatei) {
        aendere(d.id) { $0.pdf = !d.pdf }
        if d.istBild { bilderPDF = !d.pdf } else { anderePDF = !d.pdf }
    }

    private func verschieben(_ id: UUID, um schritt: Int) {
        guard let i = p.dateien[p.gewaehlt]?.firstIndex(where: { $0.id == id }),
              p.dateien[p.gewaehlt]!.indices.contains(i + schritt) else { return }
        p.dateien[p.gewaehlt]!.swapAt(i, i + schritt)
    }

    /// Ablagefläche, bleibt beim Scrollen sichtbar.
    private var ablage: some View {
        VStack(spacing: 10) {
            Label("Dateien hierher ziehen", systemImage: "arrow.down.doc")
                .foregroundStyle(ueberZone ? Color.accentColor : Color.secondary)
            HStack(spacing: 10) {
                Button { waehlen = true } label: { Label("Auswählen …", systemImage: "doc.badge.plus") }
                Button { meinDrive = true } label: { Label("Mein ByCS-Drive …", systemImage: "icloud") }
            }
            .buttonStyle(.bordered)
            .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.accentColor.opacity(ueberZone ? 0.12 : 0)))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .strokeBorder(ueberZone ? Color.accentColor : Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [6])))
        .padding(12)
        .disabled(anzahl == 0)
    }

    private func aufnehmen(_ neu: [AusteilDatei], in pfad: String, an stelle: Int? = nil) {
        var liste = p.dateien[pfad] ?? []
        liste.insert(contentsOf: neu.map { d in
            var d = d
            d.pdf = d.istBild ? bilderPDF : anderePDF
            return d
        }, at: min(stelle ?? liste.count, liste.count))
        p.dateien[pfad] = liste
    }

    private func hinzufuegen(_ urls: [URL], in pfad: String, an stelle: Int? = nil) {
        guard anzahl > 0, !m.laeuft else { return }
        var neu: [AusteilDatei] = [], nicht: [String] = []
        for url in urls {
            let zugriff = url.startAccessingSecurityScopedResource()
            defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
            if let daten = try? Data(contentsOf: url) { neu.append(AusteilDatei(dateiname: url.lastPathComponent, daten: daten)) }
            else { nicht.append("„\(url.lastPathComponent)“") }
        }
        if !neu.isEmpty { aufnehmen(neu, in: pfad, an: stelle) }
        if !nicht.isEmpty {
            meldung = nicht.joined(separator: ", ") + " lässt sich nicht lesen. Ganze Ordner kannst du nicht hineinziehen, nur Dateien."
        }
    }

    // MARK: Fertig

    private var vorgemerktText: String {
        let o = p.neueOrdner.count, d = p.dateiZahl
        let teile = [d > 0 ? (d == 1 ? "1 Datei" : "\(d) Dateien") : nil,
                     o > 0 ? (o == 1 ? "1 neuer Ordner" : "\(o) neue Ordner") : nil].compactMap { $0 }
        return teile.isEmpty ? "Noch nichts vorgemerkt" : teile.joined(separator: " · ")
    }

    private var fussleiste: some View {
        HStack(spacing: 16) {
            Toggle("Nummerieren", isOn: $nummerieren).fixedSize().disabled(m.laeuft)
            VStack(alignment: .leading, spacing: 4) {
                if m.laeuft {
                    Text(m.log.last?.text ?? "Wird bearbeitet …").lineLimit(1)
                    ProgressView(value: m.fortschritt ?? 0).tint(.accentColor)
                } else {
                    Text(vorgemerktText).foregroundStyle(p.etwasVorgemerkt ? .primary : .secondary).lineLimit(1)
                    if let z = m.log.last {
                        Button { ergebnis = true } label: {
                            Label(z.text, systemImage: z.art == .fehler ? "exclamationmark.triangle" : "checkmark.circle")
                                .font(.callout).lineLimit(1)
                                .foregroundStyle(z.art == .fehler ? Palette.terrakotta : Color.accentColor)
                        }
                        .buttonStyle(.borderless)
                        .help("Ergebnis je Schüler anzeigen")
                        .popover(isPresented: $ergebnis) {
                            Form { ErgebnisAbschnitt(m: m) }.formStyle(.grouped)
                                .frame(minWidth: 380, idealWidth: 440, minHeight: 320, idealHeight: 460)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { Task { await p.austeilen(m, nummerieren: nummerieren) } } label: {
                VStack(spacing: 1) {
                    Text("Fertig").fontWeight(.semibold)
                    if anzahl > 0 { Text("an \(anzahl) Schüler der \(m.klasse) austeilen").font(.caption) }
                }
                .padding(.horizontal, 10).padding(.vertical, 2)
                .fixedSize()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(anzahl == 0 || !p.etwasVorgemerkt || m.laeuft)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }
}

// MARK: - Vorlage

/// Gespeicherte Ordnerstruktur für alle Klassen bearbeiten. Bei den Schülern ändert sich dadurch nichts.
struct VorlageEditor: View {
    @ObservedObject var m: Austeilen
    @Environment(\.dismiss) private var dismiss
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
        NavigationStack {
            Form {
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
                    Button { m.baum.append(OrdnerKnoten(name: "")) } label: { Label("Fach hinzufügen", systemImage: "plus.circle") }
                } header: {
                    Text("Ordnerstruktur")
                } footer: {
                    Text("Gilt für alle Klassen und wird auf diesem Gerät gespeichert. Bei den Schülern ändert sich hier nichts: Mit „Vorlage › Fehlende Ordner einfügen“ merkst du die Ordner für eine Klasse vor.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Vorlage")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
            .confirmationDialog("Ordner mit Unterordnern aus der Vorlage nehmen? Bei den Schülern wird nichts gelöscht.",
                                isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                                titleVisibility: .visible) {
                Button("Entfernen", role: .destructive) {
                    if let p = loeschen, m.baum.gueltig(p) { m.baum.entferne(pfad: p) }
                    loeschen = nil
                }
                Button("Abbrechen", role: .cancel) { loeschen = nil }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 520)
        #endif
    }
}
