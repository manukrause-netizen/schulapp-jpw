import SwiftUI
import QuickLook
import UniformTypeIdentifiers

/// Modul Noten mit Notenverwaltung, Zeugniserstellung und Qualimodus.
struct NotenModulView: View {
    enum Teil: String, CaseIterable, Identifiable {
        case verwaltung = "Notenverwaltung", zeugnis = "Zeugniserstellung", quali = "Qualimodus"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .verwaltung: return "list.number"
            case .zeugnis: return "scroll"
            case .quali: return "graduationcap"
            }
        }
        var hinweis: String {
            switch self {
            case .verwaltung: return ""
            case .zeugnis: return "Zeugnistexte nach den Zeugnisvorgaben der JPW erstellen."
            case .quali: return "Qualimodus für die 9. Jahrgangsstufe."
            }
        }
    }
    @AppStorage("v2.notenTeil") private var teil: Teil = .verwaltung

    var body: some View {
        Group {
            switch teil {
            case .verwaltung: NotenVerwaltungView()
            case .zeugnis: ZeugnisErstellungView()
            case .quali: QualiView()
            }
        }
        .navigationTitle("Noten")
        .bereichsWahl(titel: "Noten") {
            Picker("Bereich", selection: $teil) {
                ForEach(Teil.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }
}

/// Erklärung am unteren Bildschirmrand (Noten, Zeugniserstellung, Qualimodus).
struct ErklaerLeiste: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.footnote).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.vertical, 10)
            .background(.background)
    }
}

// MARK: - Daten

extension SyncStore {
    private static func gewichtSchluessel(_ klasse: UUID, _ fach: String) -> String { klasse.uuidString + "|" + fach }

    /// Gewicht einer Probe (2- oder 3-fach) für Klasse und Fach.
    func probenGewicht(klasse: UUID, fach: String) -> Int {
        let e = doc.einstellungen
        return e.probenGewichtJe?[Self.gewichtSchluessel(klasse, fach)] ?? e.probenGewicht ?? 2
    }

    func setzeProbenGewicht(_ g: Int, klasse: UUID, fach: String) {
        aendern { d in
            var je = d.einstellungen.probenGewichtJe ?? [:]
            je[Self.gewichtSchluessel(klasse, fach)] = g
            d.einstellungen.probenGewichtJe = je
            d.einstellungen.geaendert = Date()
        }
    }

    /// Leistungsnachweis mit allen Noten in einem Schritt speichern (0 = keine Note).
    func speichere(_ nw: Leistungsnachweis, werte: [UUID: Int]) {
        var n = nw
        n.datum = Tag.start(n.datum)
        n.geaendert = Date()
        let jetzt = Date()
        aendern { d in
            if let i = d.nachweise.firstIndex(where: { $0.id == n.id }) { d.nachweise[i] = n } else { d.nachweise.append(n) }
            for (schueler, wert) in werte {
                if let i = d.noten.firstIndex(where: { $0.nachweis == n.id && $0.schueler == schueler && !$0.geloescht }) {
                    if wert == 0 {
                        d.noten[i].geloescht = true
                    } else {
                        d.noten[i].note = wert
                    }
                    d.noten[i].art = n.art; d.noten[i].datum = n.datum; d.noten[i].thema = n.thema; d.noten[i].fach = n.fach
                    d.noten[i].gewicht = n.gewicht
                    d.noten[i].geaendert = jetzt
                } else if wert > 0 {
                    d.noten.append(Note(klasse: n.klasse, schueler: schueler, fach: n.fach, art: n.art, note: wert,
                                        datum: n.datum, thema: n.thema, nachweis: n.id, gewicht: n.gewicht, geaendert: jetzt))
                }
            }
        }
    }

    /// Eine Note in der Tabelle setzen oder entfernen (0).
    func setzeNote(_ wert: Int, nachweis nw: Leistungsnachweis, schueler: UUID) {
        speichere(nw, werte: [schueler: wert])
    }

    /// Leistungsnachweis samt Noten löschen.
    func loesche(nachweis nw: Leistungsnachweis) {
        let jetzt = Date()
        aendern { d in
            if let i = d.nachweise.firstIndex(where: { $0.id == nw.id }) { d.nachweise[i].geloescht = true; d.nachweise[i].geaendert = jetzt }
            for i in d.noten.indices where d.noten[i].nachweis == nw.id && !d.noten[i].geloescht {
                d.noten[i].geloescht = true; d.noten[i].geaendert = jetzt
            }
        }
    }

    /// Fächer, die in der Klasse unterrichtet werden oder schon Noten haben.
    func notenFaecher(klasse: UUID) -> [String] {
        var f = Set(doc.planStunden.aktiv.filter { $0.alleKlassen.contains(klasse) }.flatMap(\.alleFaecher))
        f.formUnion(doc.noten.aktiv.filter { $0.klasse == klasse }.map(\.fach))
        f.formUnion(doc.nachweise.aktiv.filter { $0.klasse == klasse }.map(\.fach))
        // Alle Fächer, die bei der Klasse angekreuzt sind (auch nicht selbst unterrichtete).
        f.formUnion(doc.klassen.first { $0.id == klasse }?.faecher ?? [])
        f.remove("")
        f.remove("Klassenrat")
        f.subtract(Faecher.ohneNoten)
        return f.sorted { (Faecher.alle.firstIndex(of: $0) ?? 999, $0) < (Faecher.alle.firstIndex(of: $1) ?? 999, $1) }
    }
}

/// Alles, was Tabelle, CSV und PDF brauchen.
struct NotenTabelle {
    let klasse: Klasse
    let fach: String
    let probe: Int
    let nachweise: [Leistungsnachweis]
    let schueler: [Schueler]
    private let index: [String: Note]
    private let einzelnoten: [UUID: [Note]]
    private let alle: [UUID: [Note]]

    @MainActor init(store: SyncStore, klasse: Klasse, fach: String) {
        self.klasse = klasse
        self.fach = fach
        probe = store.probenGewicht(klasse: klasse.id, fach: fach)
        nachweise = store.doc.nachweise.aktiv.filter { $0.klasse == klasse.id && $0.fach == fach }
            .sorted { ($0.datum, $0.art.kurz) < ($1.datum, $1.art.kurz) }
        // Bei Wahlfächern (Religion/Ethik, Wahlpflicht, Kunst/Musik) nur, wer das Fach hat.
        schueler = klasse.schuelerSortiert.filter { $0.belegt(fach) }
        let ids = Set(nachweise.map(\.id))
        let noten = store.doc.noten.aktiv.filter { $0.klasse == klasse.id && $0.fach == fach }
        var idx: [String: Note] = [:]
        for n in noten { if let nw = n.nachweis, ids.contains(nw) { idx[nw.uuidString + n.schueler.uuidString] = n } }
        index = idx
        einzelnoten = Dictionary(grouping: noten.filter { $0.nachweis == nil || !ids.contains($0.nachweis!) }.sorted { $0.datum < $1.datum },
                                 by: \.schueler)
        alle = Dictionary(grouping: noten.filter { $0.nachweis == nil || ids.contains($0.nachweis!) }, by: \.schueler)
    }

    func note(_ nw: Leistungsnachweis, _ s: Schueler) -> Note? { index[nw.id.uuidString + s.id.uuidString] }
    func einzel(_ s: Schueler) -> [Note] { einzelnoten[s.id] ?? [] }
    func schnitt(_ s: Schueler) -> Double? { NotenAbschnitt.schnitt(alle[s.id] ?? [], probe: probe) }
    /// Schnitt mit einer gedachten Note in der nächsten Probe.
    func schnitt(_ s: Schueler, mitProbe w: Int) -> Double? {
        NotenAbschnitt.schnitt((alle[s.id] ?? []) + [Note(klasse: klasse.id, schueler: s.id, fach: fach, art: .probe, note: w, datum: Date())], probe: probe)
    }

    /// Klassenschnitt eines Leistungsnachweises (ungewichtet).
    func klassenschnitt(_ nw: Leistungsnachweis) -> Double? {
        let w = schueler.compactMap { note(nw, $0)?.note }
        return w.isEmpty ? nil : Double(w.reduce(0, +)) / Double(w.count)
    }

    static func zahl(_ d: Double?) -> String {
        guard let d else { return "–" }
        return d.formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: "de_DE")))
    }

    static func faktorText(_ g: Double) -> String { g == 0.5 ? "½" : "\(Int(g))" }

    static func datum(_ d: Date) -> String { d.formatted(.dateTime.day(.twoDigits).month(.twoDigits)) }

    static func einzelText(_ n: [Note]) -> String { n.map { "\($0.note)" + $0.art.kurz.lowercased() }.joined(separator: " ") }

    /// CSV für Excel (Semikolon, UTF-8 mit BOM).
    func csv() -> String {
        func feld(_ s: String) -> String { s.contains(";") || s.contains("\"") ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s }
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year()
        var kopf = ["Nachname", "Vorname", "Besonderheiten", "Einzelnoten"]
        kopf += nachweise.map { "\($0.art.rawValue) \(Note.gewichtText($0.gewicht ?? $0.art.gewicht(probe: probe))) \($0.datum.formatted(df))" + ($0.thema.isEmpty ? "" : " " + $0.thema) }
        kopf += ["Schnitt"]
        var zeilen = [kopf.map(feld).joined(separator: ";")]
        for s in schueler {
            var z = [s.nachname, s.vorname, s.kuerzel.joined(separator: " "), Self.einzelText(einzel(s))]
            z += nachweise.map { note($0, s).map { "\($0.note)" } ?? "" }
            z += [schnitt(s).map { Self.zahl($0) } ?? ""]
            zeilen.append(z.map(feld).joined(separator: ";"))
        }
        var ks = ["Klassenschnitt", "", "", ""]
        ks += nachweise.map { klassenschnitt($0).map { Self.zahl($0) } ?? "" }
        ks += [""]
        zeilen.append(ks.joined(separator: ";"))
        return "\u{FEFF}" + zeilen.joined(separator: "\r\n") + "\r\n"
    }

    /// Notenliste als PDF (A4 quer, bei vielen Schülern mehrere Seiten).
    /// Seiten der Notenliste (bei vielen Schülern mehrere).
    @MainActor func seiten() -> [AnyView] {
        let proSeite = 26
        let teile = stride(from: 0, to: max(schueler.count, 1), by: proSeite).map { Array(schueler[$0..<min($0 + proSeite, schueler.count)]) }
        return teile.enumerated().map { i, teil in
            AnyView(NotenlisteSeite(t: self, schueler: teil, letzte: i == teile.count - 1, seite: i + 1, von: teile.count))
        }
    }

    /// Notenliste als PDF (A4 quer).
    @MainActor func pdf() -> URL? {
        PDFSchreiber.schreibe("Notenliste \(klasse.name) \(fach)", quer: true, seiten: seiten())
    }

    /// Notenlisten aller Fächer mit Noten in einem PDF.
    @MainActor static func pdfAlleFaecher(store: SyncStore, klasse: Klasse) -> URL? {
        let seiten = store.notenFaecher(klasse: klasse.id)
            .map { NotenTabelle(store: store, klasse: klasse, fach: $0) }
            .filter { t in !t.nachweise.isEmpty || t.schueler.contains { s in !t.einzel(s).isEmpty } }
            .flatMap { $0.seiten() }
        guard !seiten.isEmpty else { return nil }
        return PDFSchreiber.schreibe("Notenlisten \(klasse.name) alle Fächer", quer: true, seiten: seiten)
    }
}

/// Schreibt SwiftUI-Seiten als PDF (A4) in den temporären Ordner.
@MainActor
enum PDFSchreiber {
    static func schreibe(_ name: String, quer: Bool, seiten: [AnyView]) -> URL? {
        let breite: CGFloat = quer ? 842 : 595, hoehe: CGFloat = quer ? 595 : 842
        let url = ExportOrdner.datei(name.replacingOccurrences(of: "/", with: "-") + ".pdf")
        var box = CGRect(x: 0, y: 0, width: breite, height: hoehe)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        for seite in seiten {
            let r = ImageRenderer(content: seite.frame(width: breite, height: hoehe).mitCopyright())
            r.render { _, zeichne in
                ctx.beginPDFPage(nil)
                zeichne(ctx)
                ctx.endPDFPage()
            }
        }
        ctx.closePDF()
        return url
    }
}

/// Übersicht: Schnitte aller Schüler in allen Fächern.
struct NotenUebersicht {
    let klasse: Klasse
    let faecher: [String]
    let schueler: [Schueler]
    private let schnitte: [String: Double]

    @MainActor init(store: SyncStore, klasse: Klasse) {
        self.klasse = klasse
        schueler = klasse.schuelerSortiert
        var f: [String] = []
        var sn: [String: Double] = [:]
        for fach in store.notenFaecher(klasse: klasse.id) {
            let t = NotenTabelle(store: store, klasse: klasse, fach: fach)
            var hat = false
            for s in t.schueler { if let x = t.schnitt(s) { sn[fach + s.id.uuidString] = x; hat = true } }
            if hat { f.append(fach) }
        }
        faecher = f
        schnitte = sn
    }

    func schnitt(_ s: Schueler, _ fach: String) -> Double? { schnitte[fach + s.id.uuidString] }

    /// Mittel der Fachschnitte einer Schülerin / eines Schülers.
    func gesamt(_ s: Schueler) -> Double? {
        let w = faecher.compactMap { schnitt(s, $0) }
        return w.isEmpty ? nil : w.reduce(0, +) / Double(w.count)
    }

    func klassenschnitt(_ fach: String) -> Double? {
        let w = schueler.compactMap { schnitt($0, fach) }
        return w.isEmpty ? nil : w.reduce(0, +) / Double(w.count)
    }

    func csv() -> String {
        var zeilen = [(["Nachname", "Vorname", "Besonderheiten"] + faecher + ["Ø aller Fächer"]).joined(separator: ";")]
        for s in schueler {
            let z = [s.nachname, s.vorname, s.kuerzel.joined(separator: " ")]
                + faecher.map { schnitt(s, $0).map { NotenTabelle.zahl($0) } ?? "" } + [gesamt(s).map { NotenTabelle.zahl($0) } ?? ""]
            zeilen.append(z.joined(separator: ";"))
        }
        zeilen.append((["Klassenschnitt", "", ""] + faecher.map { klassenschnitt($0).map { NotenTabelle.zahl($0) } ?? "" } + [""]).joined(separator: ";"))
        return "\u{FEFF}" + zeilen.joined(separator: "\r\n") + "\r\n"
    }

    @MainActor func pdf() -> URL? {
        let proSeite = 26
        let teile = stride(from: 0, to: max(schueler.count, 1), by: proSeite).map { Array(schueler[$0..<min($0 + proSeite, schueler.count)]) }
        let seiten = teile.enumerated().map { i, teil in
            AnyView(NotenUebersichtSeite(u: self, schueler: teil, letzte: i == teile.count - 1, seite: i + 1, von: teile.count))
        }
        return PDFSchreiber.schreibe("Notenübersicht \(klasse.name)", quer: true, seiten: seiten)
    }
}

struct CSVDatei: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var text: String
    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws {
        text = String(data: configuration.file.regularFileContents ?? Data(), encoding: .utf8) ?? ""
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

// MARK: - Notentabelle

struct NotenVerwaltungView: View {
    @EnvironmentObject private var store: SyncStore
    @AppStorage("v2.notenKlasse") private var klasseID = ""
    @Environment(\.imOrt) private var imOrt
    @AppStorage("v2.notenFach") private var fachWahl = ""
    @State private var bearbeiten: Leistungsnachweis?
    @State private var istNeu = false
    @State private var einzel: Schueler?
    @State private var info: Schueler?
    @State private var vorschau: URL?
    @State private var csv: CSVDatei?
    @State private var csvExport = false
    @State private var byCSMeldung: String?
    /// Gewählte Zelle für die Zifferntasten.
    @State private var ziel: NotenZiel?
    @State private var breite: CGFloat = 1000

    static let uebersicht = "Übersicht aller Fächer"
    private let nameBreite: CGFloat = 190
    private let zelle: CGFloat = 80

    private var klassen: [Klasse] {
        store.doc.klassen.aktiv.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var klasse: Klasse? { klassen.first { $0.id.uuidString == klasseID } ?? klassen.first }
    private func fach(_ k: Klasse) -> String {
        if !fachWahl.isEmpty && !Faecher.ohneNoten.contains(fachWahl) { return fachWahl }
        return store.notenFaecher(klasse: k.id).first ?? ""
    }

    var body: some View {
        if let k = klasse {
            let f = fach(k)
            let t = NotenTabelle(store: store, klasse: k, fach: f)
            VStack(alignment: .leading, spacing: 0) {
                kopfzeile(k, f, t)
                Divider()
                if f == Self.uebersicht {
                    uebersichtTabelle(NotenUebersicht(store: store, klasse: k))
                } else if f.isEmpty {
                    ContentUnavailableView("Fach wählen", systemImage: "book",
                                           description: Text("Wähle oben ein Fach. Fächer aus deinem Stundenplan stehen ganz oben."))
                } else if t.schueler.isEmpty {
                    ContentUnavailableView("Keine Schüler", systemImage: "person.3",
                                           description: Text((k.schueler ?? []).isEmpty
                                                             ? "Trage die Schüler unter Einstellungen → Klassen → \(k.name) ein."
                                                             : "In \(k.name) hat niemand \(f) gewählt. Die Fächerwahl steht unter Einstellungen → Klassen → \(k.name) → Fächerwahl."))
                } else {
                    tabelle(t)
                }
            }
            .sheet(item: $bearbeiten) { nw in NachweisBearbeiten(nw: nw, istNeu: istNeu) }
            .sheet(item: $einzel) { s in EinzelnotenView(klasse: k.id, fach: f, schueler: s) }
            .sheet(item: $info) { s in
                SchuelerNotenView(klasse: k, schueler: s, fach: f.isEmpty || f == Self.uebersicht ? nil : f)
            }
            .pdfVorschau($vorschau)
            .fileExporter(isPresented: $csvExport, document: csv, contentType: .commaSeparatedText,
                          defaultFilename: "Notenliste \(k.name) \(f)") { _ in }
            .alert("ByCS-Drive", isPresented: Binding(get: { byCSMeldung != nil }, set: { if !$0 { byCSMeldung = nil } })) {
                Button("OK") { byCSMeldung = nil }
            } message: { Text(byCSMeldung ?? "") }
        } else {
            ContentUnavailableView("Keine Klassen", systemImage: "person.3",
                                   description: Text("Lege zuerst unter Einstellungen → Klassen eine Klasse an."))
        }
    }

    private func kopfzeile(_ k: Klasse, _ f: String, _ t: NotenTabelle) -> some View {
        let unterrichtet = store.notenFaecher(klasse: k.id)
        // Aufbau wie bei der Zeugniserstellung: Auswahl links, „Mehr“ rechts.
        return HStack(alignment: .center, spacing: 12) {
            // Bricht bei wenig Platz um (iPad hochkant), statt dass Auswahl und Knopf übereinander laufen.
            FlussLayout(abstand: 12) {
                if !imOrt {
                    Picker("Klasse", selection: Binding(get: { k.id.uuidString },
                                                        set: { klasseID = $0; fachWahl = "" })) {
                        ForEach(klassen) { Text($0.name).tag($0.id.uuidString) }
                    }
                    .dropDown(k.name, titel: "Klasse")
                }
                Picker("Fach", selection: Binding(get: { f }, set: { fachWahl = $0 })) {
                    if f.isEmpty { Text("Bitte wählen").tag("") }
                    Text(Self.uebersicht).tag(Self.uebersicht)
                    if !unterrichtet.isEmpty {
                        Section("Fächer der Klasse") { ForEach(unterrichtet, id: \.self) { Text($0).tag($0) } }
                    }
                    Section("Alle Fächer") {
                        ForEach(Faecher.mitNoten.filter { !unterrichtet.contains($0) }, id: \.self) { Text($0).tag($0) }
                    }
                }
                .dropDown(f, titel: "Fach")
            }
            Spacer(minLength: 8)
            // Aktionen rechts, nur als Symbole: „+“ (neuer Leistungsnachweis) links von „…“ (Mehr).
            HStack(spacing: 18) {
                Button {
                    istNeu = true
                    bearbeiten = Leistungsnachweis(klasse: k.id, fach: f, art: .probe, datum: Tag.start(Date()))
                } label: { Image(systemName: "plus.circle").font(.title3) }
                    .buttonStyle(.borderless)
                    .help("Neuer Leistungsnachweis")
                    .accessibilityLabel("Neuer Leistungsnachweis")
                    .disabled(f.isEmpty || f == Self.uebersicht || (k.schueler ?? []).isEmpty)
                menue(t).fixedSize()
            }
        }
        .padding(.horizontal).padding(.vertical, 10)
    }

    private func menue(_ t: NotenTabelle) -> some View {
        let uebersicht = t.fach == Self.uebersicht
        return Menu {
            if !uebersicht {
                Button("Notenliste \(t.fach) (PDF)", systemImage: "doc.richtext") { vorschau = t.pdf() }
            }
            Button("Notenlisten aller Fächer (PDF)", systemImage: "doc.richtext.fill") {
                vorschau = NotenTabelle.pdfAlleFaecher(store: store, klasse: t.klasse)
            }
            Button("Übersicht aller Schnitte (PDF)", systemImage: "tablecells.badge.ellipsis") {
                vorschau = NotenUebersicht(store: store, klasse: t.klasse).pdf()
            }
            Divider()
            Menu("Notenbericht einzelner Schüler (PDF)", systemImage: "chart.xyaxis.line") {
                ForEach(t.schueler) { s in
                    Button("\(s.nachname), \(s.vorname)") { vorschau = NotenBericht.pdf(store: store, klasse: t.klasse, schueler: [s]) }
                }
            }
            Button("Notenberichte der ganzen Klasse (PDF)", systemImage: "doc.on.doc") {
                vorschau = NotenBericht.pdf(store: store, klasse: t.klasse, schueler: t.schueler)
            }
            Divider()
            if t.klasse.quelle != nil, !uebersicht {
                Button("Notenliste \(t.fach) an Klassenleitung senden", systemImage: "paperplane") {
                    Task {
                        do {
                            try await KlassenByCS.shared.notenlisteSenden(t.klasse, fach: t.fach, store: store)
                            byCSMeldung = "Die Notenliste \(t.fach) liegt in deinem ByCS-Drive (Ordner „\(Notenliste.ordner)“) und ist nur für \(t.klasse.klassenleitungName ?? "die Klassenleitung") freigegeben."
                        } catch { byCSMeldung = error.localizedDescription }
                    }
                }
            }
            if t.klasse.klassenleitung == true, t.klasse.quelle == nil {
                Button("Notenlisten der Fachlehrkräfte abrufen", systemImage: "tray.and.arrow.down") {
                    Task {
                        do {
                            DriveBrowser.shared.ladeStart()
                            let n = try await KlassenByCS.shared.notenlistenEmpfangen(store)
                            byCSMeldung = n == 0 ? "Keine neuen oder geänderten Notenlisten." : "\(n) Notenliste(n) übernommen."
                        } catch { byCSMeldung = error.localizedDescription }
                    }
                }
            }
            Divider()
            Button(uebersicht ? "Übersicht als CSV (Excel)" : "Notenliste als CSV (Excel)", systemImage: "tablecells") {
                csv = CSVDatei(text: uebersicht ? NotenUebersicht(store: store, klasse: t.klasse).csv() : t.csv())
                csvExport = true
            }
        } label: { Image(systemName: "ellipsis.circle").font(.title3) }
            .menuIndicator(.hidden)
            .help("Mehr")
            .accessibilityLabel("Mehr")
            .disabled(t.fach.isEmpty || t.schueler.isEmpty)
    }

    // MARK: Tabelle mit Namensbalken

    /// Feste Höhen, damit Namensbalken links und Notenspalten rechts genau auf einer Linie liegen.
    private let kopfH: CGFloat = 66
    private let zeileH: CGFloat = 56
    private let fussH: CGFloat = 40
    private let balkenBreite: CGFloat = 240   // wie die Schülerliste der Zeugniserstellung (ListeMitDetail)

    /// Wie in der Zeugniserstellung: die Schüler links in einem eigenen Balken (weiße Liste auf grauem Grund),
    /// rechts daneben die Noten. Beide Seiten scrollen gemeinsam nach unten, die Noten zusätzlich zur Seite.
    private func mitNamenBalken<R: View>(_ schueler: [Schueler], klasse: Klasse?,
                                         @ViewBuilder rechts: () -> R) -> some View {
        let inhalt = rechts()
        return GeometryReader { geo in
            ScrollViewReader { leser in
            ScrollView(.vertical) {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: kopfH + 1)
                        VStack(spacing: 0) {
                            ForEach(Array(schueler.enumerated()), id: \.element.id) { i, s in
                                if i > 0 { ListenTrenner() }
                                nameZeile(s, klasse: klasse).frame(height: zeileH)
                                    .background(ziel?.schueler == s.id ? Color.accentColor.opacity(0.10) : Color.clear)
                                    .id("name-" + s.id.uuidString)
                            }
                        }
                        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.kachel))
                        Color.clear.frame(height: 1)
                        Text("Klassenschnitt").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                            .frame(height: fussH).padding(.leading, 16)
                    }
                    .padding(.horizontal, 16).padding(.bottom, 16)
                    .frame(width: balkenBreite)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(NotenGrund())
                    Rectangle().fill(Color.primary.opacity(0.1)).frame(width: 0.5)
                    ScrollView(.horizontal) {
                        inhalt.padding(.horizontal, 12).padding(.bottom, 16)
                    }
                }
                .frame(minHeight: geo.size.height, alignment: .top)
            }
            // Beim Weiterspringen bleibt die gewählte Zeile sichtbar.
            .onChange(of: ziel) { _, z in
                if let z { withAnimation(.snappy) { leser.scrollTo("name-" + z.schueler.uuidString, anchor: .center) } }
            }
            }
        }
    }

    /// Name antippen öffnet die Notenübersicht des Schülers (Noten, Verlauf, Export).
    private func nameZeile(_ s: Schueler, klasse: Klasse?) -> some View {
        Button { info = s } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(s.nachname), \(s.vorname)").lineLimit(1).foregroundStyle(.primary)
                    if !s.kuerzel.isEmpty {
                        Text(s.kuerzel.joined(separator: " ")).font(.caption2).foregroundStyle(Palette.kupfer)
                            .help(Schueler.kuerzelLegende)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            if let klasse {
                Button("Notenbericht als PDF", systemImage: "chart.xyaxis.line") {
                    vorschau = NotenBericht.pdf(store: store, klasse: klasse, schueler: [s])
                }
            }
        }
    }

    /// Dünne Linie über die ganze Tabellenbreite (unter dem Kopf, über dem Klassenschnitt).
    private var tabellenLinie: some View {
        Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 1).gridCellUnsizedAxes(.horizontal)
    }

    private func uebersichtTabelle(_ u: NotenUebersicht) -> some View {
        mitNamenBalken(u.schueler, klasse: klasse) {
            Grid(alignment: .center, horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    ForEach(u.faecher, id: \.self) { f in
                        Button { fachWahl = f } label: {
                            VStack(spacing: 2) {
                                Circle().fill(FachFarbe.farbe(f)).frame(width: 8, height: 8)
                                Text(f).font(.caption2.weight(.semibold)).lineLimit(2).multilineTextAlignment(.center)
                                    .minimumScaleFactor(0.8)
                            }
                            .frame(width: zelle - 4, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("\(f) öffnen")
                        .frame(width: zelle)
                    }
                    Text("Ø alle").font(.caption.weight(.semibold)).frame(width: 64)
                }
                .frame(height: kopfH)
                tabellenLinie
                ForEach(Array(u.schueler.enumerated()), id: \.element.id) { i, s in
                    if i > 0 { ListenTrenner(einzug: 0) }
                    GridRow {
                        ForEach(u.faecher, id: \.self) { f in
                            let x = u.schnitt(s, f)
                            Text(NotenTabelle.zahl(x)).font(.callout.monospacedDigit())
                                .foregroundStyle(x == nil ? Color.secondary : ((x ?? 0) > 4.5 ? Palette.terrakotta : Color.primary))
                                .frame(width: zelle)
                        }
                        let g = u.gesamt(s)
                        Text(NotenTabelle.zahl(g)).font(.callout.monospacedDigit().weight(.semibold))
                            .foregroundStyle((g ?? 0) > 4.5 ? Palette.terrakotta : Color.primary)
                            .frame(width: 64)
                    }
                    .frame(height: zeileH)
                }
                tabellenLinie
                GridRow {
                    ForEach(u.faecher, id: \.self) { f in
                        Text(NotenTabelle.zahl(u.klassenschnitt(f))).font(.caption.monospacedDigit()).frame(width: zelle)
                    }
                    Text("").frame(width: 64)
                }
                .frame(height: fussH)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if u.faecher.isEmpty { ErklaerLeiste(text: "In dieser Klasse gibt es noch keine Noten.") }
        }
    }

    private func tabelle(_ t: NotenTabelle) -> some View {
        mitNamenBalken(t.schueler, klasse: t.klasse) {
            VStack(alignment: .leading, spacing: 12) {
                raster(t)
                if t.nachweise.isEmpty {
                    Text("Lege mit „+ Leistungsnachweis“ die erste Probe, Kurzprobe oder mündliche Note für die ganze Klasse an. Einzelne Noten trägst du in der Spalte „Einzeln“ ein.")
                        .font(.callout).foregroundStyle(.secondary).frame(maxWidth: 420, alignment: .leading)
                }
            }
        }
        .background(GeometryReader { g in
            Color.clear.onAppear { breite = g.size.width }.onChange(of: g.size.width) { _, b in breite = b }
        })
        // Zifferntasten: neben der Tabelle, auf schmalen Bildschirmen darunter.
        .safeAreaInset(edge: .trailing, spacing: 0) { if breit { ziffern(t, seitlich: true) } }
        .safeAreaInset(edge: .bottom, spacing: 0) { if !breit { ziffern(t, seitlich: false) } }
        .onChange(of: t.fach) { ziel = nil }
        .onChange(of: t.klasse.id) { ziel = nil }
    }

    private var breit: Bool { breite > 880 }

    @ViewBuilder private func ziffern(_ t: NotenTabelle, seitlich: Bool) -> some View {
        if let z = ziel, let nw = t.nachweise.first(where: { $0.id == z.nachweis }), let s = t.schueler.first(where: { $0.id == z.schueler }) {
            ZiffernTasten(tabelle: t, nachweis: nw, schueler: s, seitlich: seitlich,
                          setzen: { w in store.setzeNote(w, nachweis: nw, schueler: s.id); springe(t, nw, s, 1) },
                          zurueck: { springe(t, nw, s, -1) },
                          schliessen: { ziel = nil })
        }
    }

    /// Zum nächsten oder vorigen Kind. Nach dem letzten Kind bleibt die Auswahl stehen.
    private func springe(_ t: NotenTabelle, _ nw: Leistungsnachweis, _ s: Schueler, _ schritt: Int) {
        guard let i = t.schueler.firstIndex(where: { $0.id == s.id }), t.schueler.indices.contains(i + schritt) else { return }
        ziel = NotenZiel(nachweis: nw.id, schueler: t.schueler[i + schritt].id)
    }

    private func raster(_ t: NotenTabelle) -> some View {
        Grid(alignment: .center, horizontalSpacing: 0, verticalSpacing: 0) {
            // Kopf
            GridRow {
                Text("Einzeln").font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(width: 90)
                ForEach(t.nachweise) { nw in
                    Button { istNeu = false; bearbeiten = nw } label: {
                        VStack(spacing: 1) {
                            Text(nw.art.kurz + " ×" + NotenTabelle.faktorText(nw.gewicht ?? nw.art.gewicht(probe: t.probe))).font(.caption.weight(.bold))
                            Text(NotenTabelle.datum(nw.datum)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                            if !nw.thema.isEmpty {
                                Text(nw.thema).font(.caption2).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.center)
                                    .minimumScaleFactor(0.8)
                            }
                        }
                        .padding(.horizontal, 3)
                        .frame(width: zelle - 4, height: 58)
                        .foregroundStyle(nw.art == .probe ? Color.primary : Color.secondary)
                        .overlay(alignment: .topTrailing) {
                            if nw.von != nil { Image(systemName: "tray.and.arrow.down.fill").font(.system(size: 8)).padding(3).foregroundStyle(.secondary) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(nw.art.rawValue + (nw.thema.isEmpty ? "" : ": " + nw.thema) + (nw.von.map { " · geschickt von " + $0 } ?? ""))
                    .frame(width: zelle)
                }
                Text("Ø").font(.caption.weight(.semibold)).frame(width: 60)
            }
            .frame(height: kopfH)
            tabellenLinie
            ForEach(Array(t.schueler.enumerated()), id: \.element.id) { i, s in
                if i > 0 { ListenTrenner(einzug: 0) }
                GridRow {
                    Button { einzel = s } label: {
                        Text(t.einzel(s).isEmpty ? "+" : NotenTabelle.einzelText(t.einzel(s)))
                            .font(.callout.monospacedDigit()).lineLimit(1)
                            .foregroundStyle(t.einzel(s).isEmpty ? Color.secondary : Color.primary)
                            .frame(width: 86, height: 34).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .frame(width: 90)
                    ForEach(t.nachweise) { nw in notenZelle(t, nw, s) }
                    let sn = t.schnitt(s)
                    Text(NotenTabelle.zahl(sn)).font(.callout.monospacedDigit().weight(.semibold))
                        .foregroundStyle((sn ?? 0) > 4.5 ? Palette.terrakotta : Color.primary)
                        .frame(width: 60)
                }
                .frame(height: zeileH)
            }
            tabellenLinie
            GridRow {
                Text("").frame(width: 90)
                ForEach(t.nachweise) { nw in
                    Text(NotenTabelle.zahl(t.klassenschnitt(nw))).font(.caption.monospacedDigit()).frame(width: zelle)
                }
                Text("").frame(width: 60)
            }
            .frame(height: fussH)
        }
    }

    /// Zelle antippen, dann Ziffer um Ziffer eintragen.
    private func notenZelle(_ t: NotenTabelle, _ nw: Leistungsnachweis, _ s: Schueler) -> some View {
        let n = t.note(nw, s)
        let an = ziel == NotenZiel(nachweis: nw.id, schueler: s.id)
        return Button { ziel = an ? nil : NotenZiel(nachweis: nw.id, schueler: s.id) } label: {
            Text(n.map { "\($0.note)" } ?? "–")
                .font(.body.monospacedDigit().weight(n == nil ? .regular : .semibold))
                .foregroundStyle(n == nil ? Color.secondary : ((n?.note ?? 0) >= 5 ? Palette.terrakotta : Color.primary))
                .frame(width: zelle - 10, height: 44)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(an ? Color.accentColor.opacity(0.15) : Color.clear))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(an ? Color.accentColor : Color.clear, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: zelle)
        .accessibilityLabel("\(s.vorname) \(s.nachname), \(nw.art.rawValue): \(n.map { "\($0.note)" } ?? "keine Note")")
        .contextMenu {
            if n != nil {
                Button("Note entfernen", systemImage: "trash", role: .destructive) { store.setzeNote(0, nachweis: nw, schueler: s.id) }
            }
        }
    }
}

struct NotenZiel: Equatable {
    let nachweis: UUID
    let schueler: UUID
}

/// Zifferntasten 1 bis 6 für die gewählte Zelle, mit Notenspiegel und Schnitt. Am Mac und mit Tastatur geht es auch über die Ziffern.
private struct ZiffernTasten: View {
    let tabelle: NotenTabelle
    let nachweis: Leistungsnachweis
    let schueler: Schueler
    let seitlich: Bool
    let setzen: (Int) -> Void
    let zurueck: () -> Void
    let schliessen: () -> Void
    @State private var wenn = 2

    var body: some View {
        Group {
            if seitlich {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        kopf
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) { tasten }
                        VStack(spacing: 8) { leer; vorher }
                        Divider()
                        NotenSpiegel(werte: tabelle.schueler.compactMap { tabelle.note(nachweis, $0)?.note }, anzahl: tabelle.schueler.count)
                        Divider()
                        wasWaere
                    }
                    .padding(18)
                }
                .frame(width: 270)
                .overlay(alignment: .leading) { Rectangle().fill(Color.primary.opacity(0.1)).frame(width: 0.5) }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    kopf
                    HStack(spacing: 8) { tasten }
                    HStack(spacing: 8) { vorher; leer }
                }
                .padding(14)
                .overlay(alignment: .top) { Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 0.5) }
            }
        }
        .background(Palette.kachel)
    }

    private var kopf: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(schueler.vorname) \(schueler.nachname)").font(.headline).lineLimit(1)
                Text(nachweis.art.rawValue + (nachweis.thema.isEmpty ? "" : ", " + nachweis.thema)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                Text("Schnitt \(NotenTabelle.zahl(tabelle.schnitt(schueler)))").font(.subheadline.monospacedDigit())
            }
            Spacer(minLength: 4)
            Button(action: schliessen) { Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary).frame(width: 44, height: 44) }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Zifferntasten schließen")
        }
    }

    private var tasten: some View {
        ForEach(1...6, id: \.self) { w in
            let an = tabelle.note(nachweis, schueler)?.note == w
            Button { setzen(w) } label: {
                Text("\(w)").font(.title.weight(.semibold).monospacedDigit())
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(an ? Color.white : Color.primary)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(an ? Color.accentColor : Color.primary.opacity(0.07)))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(KeyEquivalent(Character("\(w)")), modifiers: [])
            .accessibilityLabel("Note \(w)")
        }
    }

    private var leer: some View {
        Button { setzen(0) } label: { Text("Leer, weiter").frame(maxWidth: .infinity, minHeight: 32) }
            .buttonStyle(.bordered)
            .keyboardShortcut("0", modifiers: [])
            .help("Keine Note für dieses Kind (Taste 0)")
    }

    private var vorher: some View {
        Button(action: zurueck) { Text("Zurück").frame(maxWidth: .infinity, minHeight: 32) }
            .buttonStyle(.bordered)
            .keyboardShortcut(.upArrow, modifiers: [])
    }

    private var wasWaere: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Was wäre, wenn").font(.subheadline.weight(.semibold))
            Picker("Note in der nächsten Probe", selection: $wenn) { ForEach(1...6, id: \.self) { Text("\($0)").tag($0) } }
                .pickerStyle(.segmented).labelsHidden()
            Text("Mit einer \(wenn) in der nächsten Probe wäre der Schnitt \(NotenTabelle.zahl(tabelle.schnitt(schueler, mitProbe: wenn))).")
                .font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Leistungsnachweis bearbeiten

/// Art, Datum, Thema und die Noten aller Schüler der Reihe nach, mit Notenspiegel.
struct NachweisBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var nw: Leistungsnachweis
    let istNeu: Bool
    @State private var werte: [UUID: Int] = [:]
    @State private var geladen = false
    @State private var loeschenFragen = false
    @State private var vorschau: URL?

    private var schueler: [Schueler] {
        (store.doc.klassen.first { $0.id == nw.klasse }?.schuelerSortiert ?? []).filter { $0.belegt(nw.fach) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Art", selection: $nw.art) {
                        ForEach(Note.Art.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: nw.art) { _, _ in nw.gewicht = nil }
                    GewichtPicker(gewicht: $nw.gewicht, standard: nw.art.gewicht(probe: store.probenGewicht(klasse: nw.klasse, fach: nw.fach)))
                    DatePicker("Datum", selection: $nw.datum, displayedComponents: .date)
                    TextField("Thema (optional)", text: $nw.thema)
                } footer: {
                    Text("\(store.klassenName(nw.klasse)) · \(nw.fach)")
                }
                Section("Noten") {
                    ForEach(schueler) { s in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(s.nachname), \(s.vorname)").lineLimit(1)
                                if !s.kuerzel.isEmpty {
                                    Text(s.kuerzel.joined(separator: " · ")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.kupfer)
                                }
                            }
                            Spacer(minLength: 8)
                            Picker(s.vorname, selection: Binding(get: { werte[s.id] ?? 0 }, set: { werte[s.id] = $0 })) {
                                Text("–").tag(0)
                                ForEach(1...6, id: \.self) { Text("\($0)").tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 280)
                        }
                    }
                }
                Section("Notenspiegel") {
                    NotenSpiegel(werte: Array(werte.values.filter { $0 > 0 }), anzahl: schueler.count)
                    Button("Übersicht als PDF exportieren", systemImage: "doc.richtext") {
                        let teile = stride(from: 0, to: max(schueler.count, 1), by: 30)
                            .map { Array(schueler[$0..<min($0 + 30, schueler.count)]) }
                        let seiten = teile.enumerated().map { i, teil in
                            AnyView(NachweisSeite(nw: nw, klasse: store.klassenName(nw.klasse), schueler: teil, werte: werte,
                                                  anzahl: schueler.count, faktor: nw.gewicht ?? nw.art.gewicht(probe: store.probenGewicht(klasse: nw.klasse, fach: nw.fach)),
                                                  letzte: i == teile.count - 1, seite: i + 1, von: teile.count))
                        }
                        vorschau = PDFSchreiber.schreibe("\(nw.art.rawValue) \(nw.fach) \(store.klassenName(nw.klasse)) \(Tag.iso(nw.datum))",
                                                         quer: false, seiten: seiten)
                    }
                }
                if !istNeu {
                    Section {
                        Button("Leistungsnachweis löschen", role: .destructive) { loeschenFragen = true }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Neuer Leistungsnachweis" : nw.art.rawValue)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        var alle = werte
                        for s in schueler where alle[s.id] == nil { alle[s.id] = 0 }
                        store.speichere(nw, werte: alle)
                        dismiss()
                    }
                }
            }
            .pdfVorschau($vorschau)
            .confirmationDialog("Leistungsnachweis mit allen Noten löschen?", isPresented: $loeschenFragen, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) { store.loesche(nachweis: nw); dismiss() }
            }
            .onAppear {
                guard !geladen else { return }
                geladen = true
                for n in store.doc.noten.aktiv where n.nachweis == nw.id { werte[n.schueler] = n.note }
            }
        }
        #if os(macOS)
        .frame(minWidth: 620, idealWidth: 680, minHeight: 560, idealHeight: 720)
        #else
        .grossesBlatt()
        #endif
    }
}

/// Anzahl je Note als Balken, Durchschnitt und fehlende Noten.
struct NotenSpiegel: View {
    let werte: [Int]
    let anzahl: Int

    var body: some View {
        let zaehlung = (1...6).map { n in werte.filter { $0 == n }.count }
        let maxi = max(zaehlung.max() ?? 1, 1)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom, spacing: 14) {
                ForEach(1...6, id: \.self) { n in
                    VStack(spacing: 4) {
                        Text("\(zaehlung[n - 1])").font(.caption.monospacedDigit())
                        RoundedRectangle(cornerRadius: 4)
                            .fill(n >= 5 ? Palette.terrakotta.opacity(0.7) : Color.accentColor.opacity(0.7))
                            .frame(width: 28, height: max(4, 70 * CGFloat(zaehlung[n - 1]) / CGFloat(maxi)))
                        Text("\(n)").font(.callout.weight(.semibold))
                    }
                }
            }
            let schnitt = werte.isEmpty ? nil : Double(werte.reduce(0, +)) / Double(werte.count)
            Text("Ø \(NotenTabelle.zahl(schnitt)) · \(werte.count) Noten" + (anzahl > werte.count ? " · \(anzahl - werte.count) ohne Note" : ""))
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Einzelnoten

/// Einzelnoten (z. B. mündlich) einer Schülerin / eines Schülers in einem Fach.
struct EinzelnotenView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let klasse: UUID
    let fach: String
    let schueler: Schueler
    @State private var bearbeiten: Note?
    @State private var istNeu = false

    var body: some View {
        let ids = Set(store.doc.nachweise.aktiv.map(\.id))
        let noten = store.doc.noten.aktiv
            .filter { $0.schueler == schueler.id && $0.fach == fach && ($0.nachweis == nil || !ids.contains($0.nachweis!)) }
            .sorted { $0.datum < $1.datum }
        NavigationStack {
            Form {
                Section {
                    if noten.isEmpty { Text("Noch keine Einzelnoten.").foregroundStyle(.secondary) }
                    ForEach(noten) { n in
                        Button { istNeu = false; bearbeiten = n } label: {
                            HStack {
                                Text("\(n.note)").font(.headline.monospacedDigit()).frame(width: 24)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(n.art.rawValue + (n.gewicht.map { " (" + Note.gewichtText($0) + ")" } ?? "") + (n.thema.isEmpty ? "" : " · " + n.thema)).lineLimit(1)
                                    Text(n.datum.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year(.twoDigits)))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Button("Note eintragen", systemImage: "plus.circle") {
                        istNeu = true
                        bearbeiten = Note(klasse: klasse, schueler: schueler.id, fach: fach, art: .muendlich, note: 3, datum: Tag.start(Date()))
                    }
                } footer: {
                    Text("Für Noten, die nur einzelne Schüler bekommen (z. B. Abfrage, Referat).")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("\(schueler.vorname) \(schueler.nachname) · \(fach)")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
            .sheet(item: $bearbeiten) { n in NoteBearbeiten(n: n, istNeu: istNeu) }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 380)
        #endif
    }
}

// MARK: - PDF

struct NotenlisteSeite: View {
    let t: NotenTabelle
    let schueler: [Schueler]
    let letzte: Bool
    let seite: Int
    let von: Int

    var body: some View {
        let spalten = t.nachweise.count
        let zelle: CGFloat = max(22, min(42, (842 - 56 - 170 - 70 - 40) / CGFloat(max(spalten, 1))))
        let schrift: CGFloat = 9
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notenliste \(t.klasse.name) · \(t.fach)").font(.system(size: 15, weight: .bold))
                    Text("Stand \(Date().formatted(.dateTime.day(.twoDigits).month(.twoDigits).year())) · Probe \(t.probe)-fach, Kurzprobe und Mündlich 1-fach, Sonstiges 0,5-fach")
                        .font(.system(size: 9))
                }
                Spacer()
                HStack(alignment: .bottom, spacing: 10) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Schulprofil.name).font(.system(size: 9, weight: .semibold))
                        Text("Schuljahr \(ZeugnisTermine.schuljahr)").font(.system(size: 9))
                    }
                    SchulLogoBild(hoehe: 38)
                }
            }
            .frame(height: 44)
            .padding(.bottom, 10)
            Grid(alignment: .center, horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    Text("Name").font(.system(size: schrift, weight: .bold)).frame(width: 170, alignment: .leading)
                    Text("Einzeln").font(.system(size: schrift, weight: .bold)).frame(width: 70)
                    ForEach(t.nachweise) { nw in
                        VStack(spacing: 0) {
                            Text(nw.art.kurz + " ×" + NotenTabelle.faktorText(nw.gewicht ?? nw.art.gewicht(probe: t.probe))).font(.system(size: schrift, weight: .bold))
                            Text(NotenTabelle.datum(nw.datum)).font(.system(size: 7))
                            if !nw.thema.isEmpty {
                                Text(nw.thema).font(.system(size: 6)).lineLimit(2).multilineTextAlignment(.center)
                            }
                        }
                        .frame(width: zelle)
                    }
                    Text("Ø").font(.system(size: schrift, weight: .bold)).frame(width: 40)
                }
                .padding(.vertical, 3)
                Rectangle().fill(.black).frame(height: 0.8).gridCellUnsizedAxes(.horizontal)
                ForEach(Array(schueler.enumerated()), id: \.element.id) { i, s in
                    GridRow {
                        HStack(spacing: 4) {
                            Text("\(s.nachname), \(s.vorname)").lineLimit(1)
                            if !s.kuerzel.isEmpty { Text(s.kuerzel.joined(separator: " ")).font(.system(size: 7, weight: .semibold)).foregroundStyle(Palette.kupfer) }
                        }
                        .font(.system(size: schrift)).frame(width: 170, alignment: .leading)
                        Text(NotenTabelle.einzelText(t.einzel(s))).font(.system(size: 8)).lineLimit(1).frame(width: 70)
                        ForEach(t.nachweise) { nw in
                            Text(t.note(nw, s).map { "\($0.note)" } ?? "").font(.system(size: schrift)).frame(width: zelle)
                        }
                        Text(t.schnitt(s).map { NotenTabelle.zahl($0) } ?? "").font(.system(size: schrift, weight: .semibold)).frame(width: 40)
                    }
                    .frame(height: 16)
                    .background(i % 2 == 1 ? Color.gray.opacity(0.12) : Color.clear)
                }
                if letzte {
                    Rectangle().fill(.black).frame(height: 0.8).gridCellUnsizedAxes(.horizontal)
                    GridRow {
                        Text("Klassenschnitt").font(.system(size: schrift, weight: .bold)).frame(width: 170, alignment: .leading)
                        Text("").frame(width: 70)
                        ForEach(t.nachweise) { nw in
                            Text(t.klassenschnitt(nw).map { NotenTabelle.zahl($0) } ?? "").font(.system(size: 7.5)).frame(width: zelle)
                        }
                        Text("").frame(width: 40)
                    }
                    .padding(.vertical, 3)
                }
            }
            Spacer(minLength: 0)
            HStack {
                Text("P = Probe · KP = Kurzprobe · M = Mündlich · S = Sonstiges · " + Schueler.kuerzelLegende)
                Spacer()
                Text("Seite \(seite) von \(von)")
            }
            .font(.system(size: 7)).foregroundStyle(.gray)
        }
        .padding(28)
        .foregroundStyle(.black)
        .background(.white)
    }
}

/// Gewichtung beim Eintragen wählen; „Standard“ folgt der Art (Probe je Klasse und Fach).
struct GewichtPicker: View {
    @Binding var gewicht: Double?
    let standard: Double

    var body: some View {
        Picker("Gewichtung", selection: Binding(get: { gewicht ?? -1 }, set: { gewicht = $0 < 0 ? nil : $0 })) {
            Text("Standard (\(Note.gewichtText(standard)))").tag(-1.0)
            ForEach(Note.gewichte, id: \.self) { Text(Note.gewichtText($0)).tag($0) }
        }
        .pickerStyle(.menu)
    }
}

struct NotenUebersichtSeite: View {
    let u: NotenUebersicht
    let schueler: [Schueler]
    let letzte: Bool
    let seite: Int
    let von: Int

    var body: some View {
        let zelle: CGFloat = max(30, min(60, (842 - 56 - 170 - 50) / CGFloat(max(u.faecher.count, 1))))
        let schrift: CGFloat = 9
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notenübersicht \(u.klasse.name) · alle Fächer").font(.system(size: 15, weight: .bold))
                    Text("Stand \(Date().formatted(.dateTime.day(.twoDigits).month(.twoDigits).year())) · gewichtete Schnitte je Fach")
                        .font(.system(size: 9))
                }
                Spacer()
                HStack(alignment: .bottom, spacing: 10) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Schulprofil.name).font(.system(size: 9, weight: .semibold))
                        Text("Schuljahr \(ZeugnisTermine.schuljahr)").font(.system(size: 9))
                    }
                    SchulLogoBild(hoehe: 38)
                }
            }
            .frame(height: 44)
            .padding(.bottom, 10)
            Grid(alignment: .center, horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    Text("Name").font(.system(size: schrift, weight: .bold)).frame(width: 170, alignment: .leading)
                    ForEach(u.faecher, id: \.self) { f in
                        Text(f).font(.system(size: 7, weight: .bold)).lineLimit(2).multilineTextAlignment(.center).frame(width: zelle)
                    }
                    Text("Ø alle").font(.system(size: schrift, weight: .bold)).frame(width: 50)
                }
                .padding(.vertical, 3)
                Rectangle().fill(.black).frame(height: 0.8).gridCellUnsizedAxes(.horizontal)
                ForEach(Array(schueler.enumerated()), id: \.element.id) { i, s in
                    GridRow {
                        HStack(spacing: 4) {
                            Text("\(s.nachname), \(s.vorname)").lineLimit(1)
                            if !s.kuerzel.isEmpty { Text(s.kuerzel.joined(separator: " ")).font(.system(size: 7, weight: .semibold)).foregroundStyle(Palette.kupfer) }
                        }
                        .font(.system(size: schrift)).frame(width: 170, alignment: .leading)
                        ForEach(u.faecher, id: \.self) { f in
                            let x = u.schnitt(s, f)
                            Text(x.map { NotenTabelle.zahl($0) } ?? "").font(.system(size: schrift))
                                .foregroundStyle((x ?? 0) > 4.5 ? Palette.terrakotta : Color.black).frame(width: zelle)
                        }
                        Text(u.gesamt(s).map { NotenTabelle.zahl($0) } ?? "").font(.system(size: schrift, weight: .semibold)).frame(width: 50)
                    }
                    .frame(height: 16)
                    .background(i % 2 == 1 ? Color.gray.opacity(0.12) : Color.clear)
                }
                if letzte {
                    Rectangle().fill(.black).frame(height: 0.8).gridCellUnsizedAxes(.horizontal)
                    GridRow {
                        Text("Klassenschnitt").font(.system(size: schrift, weight: .bold)).frame(width: 170, alignment: .leading)
                        ForEach(u.faecher, id: \.self) { f in
                            Text(u.klassenschnitt(f).map { NotenTabelle.zahl($0) } ?? "").font(.system(size: 8)).frame(width: zelle)
                        }
                        Text("").frame(width: 50)
                    }
                    .padding(.vertical, 3)
                }
            }
            Spacer(minLength: 0)
            HStack {
                Text("„Ø alle“ = Mittel der Fachschnitte · " + Schueler.kuerzelLegende)
                Spacer()
                Text("Seite \(seite) von \(von)")
            }
            .font(.system(size: 7)).foregroundStyle(.gray)
        }
        .padding(28)
        .foregroundStyle(.black)
        .background(.white)
    }
}

/// Übersicht eines Leistungsnachweises als PDF (A4 hoch): Noten aller Schüler, Notenspiegel, Schnitt.
struct NachweisSeite: View {
    let nw: Leistungsnachweis
    let klasse: String
    let schueler: [Schueler]
    let werte: [UUID: Int]
    let anzahl: Int
    let faktor: Double
    let letzte: Bool
    let seite: Int
    let von: Int

    var body: some View {
        let alle = Array(werte.values.filter { $0 > 0 })
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(nw.art.rawValue) · \(nw.fach) · Klasse \(klasse)").font(.system(size: 15, weight: .bold))
                    Text(nw.datum.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(Locale(identifier: "de_DE")))
                         + " · " + Note.gewichtText(faktor)).font(.system(size: 10))
                    if !nw.thema.isEmpty { Text("Thema: " + nw.thema).font(.system(size: 10, weight: .semibold)) }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    SchulLogoBild(hoehe: 36)
                    Text(Schulprofil.name).font(.system(size: 7, weight: .semibold))
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    Text("Name").frame(width: 300, alignment: .leading)
                    Text("Note").frame(width: 60)
                    Text("").frame(maxWidth: .infinity)
                }
                .font(.system(size: 9, weight: .bold)).padding(.vertical, 3)
                Rectangle().fill(.black).frame(height: 0.8).gridCellUnsizedAxes(.horizontal)
                ForEach(Array(schueler.enumerated()), id: \.element.id) { i, s in
                    GridRow {
                        HStack(spacing: 4) {
                            Text("\(s.nachname), \(s.vorname)")
                            if !s.kuerzel.isEmpty { Text(s.kuerzel.joined(separator: " ")).font(.system(size: 7, weight: .semibold)).foregroundStyle(Palette.kupfer) }
                        }
                        .font(.system(size: 9.5)).frame(width: 300, alignment: .leading)
                        let w = werte[s.id] ?? 0
                        Text(w > 0 ? "\(w)" : "–").font(.system(size: 10, weight: .bold))
                            .foregroundStyle(w >= 5 ? Palette.terrakotta : Color.black).frame(width: 60)
                        Text("").frame(maxWidth: .infinity)
                    }
                    .frame(height: 17)
                    .background(i % 2 == 1 ? Color.gray.opacity(0.12) : Color.clear)
                }
            }
            if letzte {
                HStack(alignment: .bottom, spacing: 30) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Notenspiegel").font(.system(size: 11, weight: .bold))
                        HStack(alignment: .bottom, spacing: 12) {
                            let z = (1...6).map { n in alle.filter { $0 == n }.count }
                            let m = max(z.max() ?? 1, 1)
                            ForEach(1...6, id: \.self) { n in
                                VStack(spacing: 2) {
                                    Text("\(z[n - 1])").font(.system(size: 8))
                                    Rectangle().fill(n >= 5 ? Palette.terrakotta.opacity(0.7) : Color.gray.opacity(0.7))
                                        .frame(width: 22, height: max(2, 60 * CGFloat(z[n - 1]) / CGFloat(m)))
                                    Text("\(n)").font(.system(size: 9, weight: .bold))
                                }
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        let schnitt = alle.isEmpty ? nil : Double(alle.reduce(0, +)) / Double(alle.count)
                        Text("Schnitt: " + NotenTabelle.zahl(schnitt)).font(.system(size: 12, weight: .bold))
                        Text("\(alle.count) Noten" + (anzahl > alle.count ? ", \(anzahl - alle.count) ohne Note" : "")).font(.system(size: 9))
                        let unter = alle.filter { $0 >= 5 }.count
                        if !alle.isEmpty {
                            Text("Note 5 und 6: \(unter) (" + (Double(unter) / Double(alle.count) * 100).formatted(.number.precision(.fractionLength(0))) + " %)")
                                .font(.system(size: 9))
                        }
                    }
                }
                .padding(.top, 6)
            }
            Spacer(minLength: 0)
            HStack {
                Text(Schueler.kuerzelLegende)
                Spacer()
                Text("Seite \(seite) von \(von)")
            }
            .font(.system(size: 7)).foregroundStyle(.gray)
        }
        .padding(32)
        .foregroundStyle(.black)
        .background(.white)
    }
}


/// Eingerückte Trennlinie zwischen zwei Zeilen, wie in Listen.
struct ListenTrenner: View {
    var einzug: CGFloat = 16
    var body: some View {
        Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 0.5).padding(.leading, einzug)
            .gridCellUnsizedAxes(.horizontal)
    }
}

/// Grauer Grund wie bei gruppierten Listen (Schülerliste der Zeugniserstellung).
struct NotenGrund: View {
    var body: some View {
        if Stil.aktuell != .pult {
            Palette.grund.ignoresSafeArea()
        } else {
            systemGrund
        }
    }

    @ViewBuilder private var systemGrund: some View {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
        #else
        Color(nsColor: .windowBackgroundColor).ignoresSafeArea()
        #endif
    }
}
