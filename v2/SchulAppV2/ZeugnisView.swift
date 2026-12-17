import SwiftUI
import QuickLook
import PDFKit
import UniformTypeIdentifiers

/// Bereich „Zeugniserstellung“ im Modul Noten.
struct ZeugnisErstellungView: View {
    @EnvironmentObject private var store: SyncStore
    @AppStorage("v2.zeugnisKlasse") private var klasseID = ""
    @AppStorage("v2.zeugnisArt") private var art: ZeugnisArt = .zwischen
    @State private var auswahl: UUID?
    @State private var vorschau: URL?
    @State private var vorgabenZeigen = false
    @State private var beitraegeZeigen = false
    @State private var saetzeZeigen = false
    @State private var meldung: String?
    @State private var sendet = false

    private var klassen: [Klasse] {
        store.doc.klassen.aktiv.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var klasse: Klasse? { klassen.first { $0.id.uuidString == klasseID } ?? klassen.first }

    var body: some View {
        if let k = klasse {
            let arten = ZeugnisArt.moeglich(jahrgang: k.jahrgang)
            let a = arten.contains(art) ? art : .zwischen
            VStack(spacing: 0) {
                kopf(k, arten: arten, art: a)
                Divider()
                if k.schuelerSortiert.isEmpty {
                    ContentUnavailableView("Keine Schüler", systemImage: "person.3",
                                           description: Text("Trage die Schüler unter Einstellungen → Klassen → \(k.name) ein."))
                } else {
                    ListeMitDetail(schueler: k.schuelerSortiert, auswahl: $auswahl) {
                        liste(k, art: a)
                    } detail: {
                        Group {
                            if let s = k.schuelerSortiert.first(where: { $0.id == auswahl }) {
                                if a == .leg && k.quelle != nil {
                                    LEGZuarbeitFormular(klasse: k, schueler: s)
                                        .id(s.id.uuidString + "zuarbeit" + k.id.uuidString)
                                } else {
                                    ZeugnisFormular(klasse: k, schueler: s, art: a)
                                        .id(s.id.uuidString + a.rawValue + k.id.uuidString)
                                }
                            } else {
                                ContentUnavailableView("Schüler wählen", systemImage: "doc.text",
                                                       description: Text("Wähle links eine Schülerin oder einen Schüler."))
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                if a == .leg && k.quelle != nil {
                    ErklaerLeiste(text: "Deine Einschätzungen gehen als LEG-Beitrag an \(k.klassenleitungName ?? "die Klassenleitung"). Sie entscheidet im Einvernehmen mit den Lehrkräften der Klasse (MSO § 18 Abs. 6).")
                } else {
                    ErklaerLeiste(text: "Zeugnistexte nach den Zeugnisvorgaben der JPW. Schuljahr \(ZeugnisTermine.schuljahr), \(a.rawValue) im \(a.praesens ? "Präsens" : "Präteritum").")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .quickLookPreview($vorschau)
            .sheet(isPresented: $vorgabenZeigen) { ZeugnisVorgabenView() }
            .sheet(isPresented: $beitraegeZeigen) { LEGBeitraegeUebersicht(klasse: k) }
            .sheet(isPresented: $saetzeZeigen) { LEGSaetzeView() }
            .alert("Lernentwicklungsgespräch", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
                Button("OK") { meldung = nil }
            } message: { Text(meldung ?? "") }
        } else {
            ContentUnavailableView("Keine Klassen", systemImage: "person.3",
                                   description: Text("Lege zuerst unter Einstellungen → Klassen eine Klasse an."))
        }
    }

    private func kopf(_ k: Klasse, arten: [ZeugnisArt], art a: ZeugnisArt) -> some View {
        HStack(spacing: 12) {
            Picker("Klasse", selection: Binding(get: { k.id.uuidString }, set: { klasseID = $0; auswahl = nil })) {
                ForEach(klassen) { Text($0.name).tag($0.id.uuidString) }
            }
            .pickerStyle(.menu).fixedSize()
            Picker("Zeugnis", selection: Binding(get: { a }, set: { art = $0 })) {
                ForEach(arten) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.menu).fixedSize()
            Spacer()
            if sendet { ProgressView().controlSize(.small) }
            if a == .leg && k.quelle != nil {
                Button("LEG-Beitrag an Klassenleitung senden", systemImage: "paperplane") { beitragSenden(k) }
                    .buttonStyle(.borderedProminent).disabled(sendet)
            }
            if a == .leg && k.klassenleitung == true && k.quelle == nil {
                Button("Beiträge abrufen", systemImage: "tray.and.arrow.down") { beitraegeAbrufen() }
                    .buttonStyle(.bordered).disabled(sendet)
                Button("Übersicht", systemImage: "person.3.sequence") { beitraegeZeigen = true }
                    .buttonStyle(.bordered)
            }
            Menu {
                Button("Alle Zeugnisse der Klasse (PDF)", systemImage: "doc.on.doc") {
                    let inhalte = k.schuelerSortiert.map { store.zeugnisInhalt(store.zeugnis(klasse: k.id, schueler: $0.id, art: a), klasse: k, schueler: $0) }
                    vorschau = ZeugnisPDF.pdf(inhalte, name: "\(a.rawValue) \(k.name)")
                }
                if a == .leg {
                    Button("Selbsteinschätzungsbogen bearbeiten …", systemImage: "pencil.and.list.clipboard") { saetzeZeigen = true }
                    Section("Ganze Klasse auf DIN A3 (mittig falten)") {
                        Button("Selbsteinschätzungsbögen", systemImage: "pencil.and.list.clipboard") { boegen(k, ich: true) }
                        if k.quelle == nil {
                            Button("Rückmeldebögen für die Kinder", systemImage: "face.smiling") { boegen(k, ich: false) }
                            Button("Protokolle", systemImage: "doc.on.doc") {
                                let inhalte = k.schuelerSortiert.map { store.zeugnisInhalt(store.zeugnis(klasse: k.id, schueler: $0.id, art: .leg), klasse: k, schueler: $0) }
                                vorschau = ZeugnisPDF.pdf(inhalte, name: "LEG-Protokolle \(k.name)").flatMap(A3Bogen.falten)
                            }
                        }
                    }
                }
                Divider()
                Button("Schule, Unterschriften und Bausteine …", systemImage: "slider.horizontal.3") { vorgabenZeigen = true }
            } label: { Label("Mehr", systemImage: "ellipsis.circle") }
                .fixedSize()
        }
        .padding(.horizontal).padding(.vertical, 10)
    }

    private func boegen(_ k: Klasse, ich: Bool) {
        let b = k.schuelerSortiert.map { store.legBogen(store.zeugnis(klasse: k.id, schueler: $0.id, art: .leg), klasse: k, schueler: $0, ich: ich) }
        vorschau = LEGBogenPDF.pdf(b, name: (ich ? "LEG-Selbsteinschätzung " : "LEG-Rückmeldung ") + k.name).flatMap(A3Bogen.falten)
    }

    private func beitragSenden(_ k: Klasse) {
        sendet = true
        Task {
            defer { sendet = false }
            do {
                let n = try await KlassenByCS.shared.legBeitragSenden(k, store: store)
                meldung = "Deine Einschätzungen zu \(n) Kindern liegen in deinem ByCS-Drive (Ordner „\(Notenliste.ordner)“) und sind nur für \(k.klassenleitungName ?? "die Klassenleitung") freigegeben. Nach Änderungen einfach erneut senden."
            } catch { meldung = error.localizedDescription }
        }
    }

    private func beitraegeAbrufen() {
        sendet = true
        Task {
            defer { sendet = false }
            do {
                DriveBrowser.shared.ladeStart()
                let n = try await KlassenByCS.shared.notenlistenEmpfangen(store)
                meldung = n == 0 ? "Keine neuen oder geänderten Beiträge." : "\(n) Notenliste(n) bzw. LEG-Beiträge übernommen."
            } catch { meldung = error.localizedDescription }
        }
    }

    private func liste(_ k: Klasse, art a: ZeugnisArt) -> some View {
        List(selection: $auswahl) {
            ForEach(k.schuelerSortiert) { s in
                let e = store.doc.zeugnisse.aktiv.first { $0.schueler == s.id && $0.art == a && $0.schuljahr == ZeugnisTermine.schuljahr }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(s.nachname), \(s.vorname)").frame(maxWidth: .infinity, alignment: .leading)
                        if !s.kuerzel.isEmpty { Text(s.kuerzel.joined(separator: " ")).font(.caption2).foregroundStyle(Palette.kupfer) }
                    }
                    Spacer()
                    if e?.fertig == true {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.salbei)
                    } else if e != nil {
                        Image(systemName: "pencil.circle").foregroundStyle(.secondary)
                    }
                }
                .tag(s.id)
            }
        }
        .listStyle(.sidebar)
    }
}

// MARK: - Formular eines Zeugnisses

struct ZeugnisFormular: View {
    let klasse: Klasse
    let schueler: Schueler
    let art: ZeugnisArt
    @EnvironmentObject private var store: SyncStore
    @State private var e: ZeugnisEintrag
    @State private var geladen: ZeugnisEintrag?
    @State private var speichern: Task<Void, Never>?
    @State private var vorschau: URL?
    @State private var agName = ""
    @State private var neuesFach = false
    @AppStorage("v2.zeugnisVorschau") private var vorschauAn = true
    @State private var vorschauDaten: Data?
    @State private var vorschauTask: Task<Void, Never>?

    init(klasse: Klasse, schueler: Schueler, art: ZeugnisArt) {
        self.klasse = klasse
        self.schueler = schueler
        self.art = art
        _e = State(initialValue: ZeugnisEintrag(klasse: klasse.id, schueler: schueler.id, schuljahr: ZeugnisTermine.schuljahr, art: art))
    }

    private var sprache: ZeugnisSprache { ZeugnisSprache(schueler) }
    private var leg: Bool { art == .leg }
    private var faecher: [String] { store.zeugnisFaecher(e) }

    /// Noten wie im Zeugnis (eingetragen oder Vorschlag).
    private var noten: [String: String] {
        var n: [String: String] = [:]
        for f in faecher { if let x = store.zeugnisNote(e, fach: f, klasse: klasse, schueler: schueler) { n[f] = x } }
        return n
    }

    var body: some View {
        let inhalt = store.zeugnisInhalt(e, klasse: klasse, schueler: schueler)
        let n = noten
        let rechnung = ZeugnisRechner.berechne(e, klasse: klasse, noten: n)
        let warn = ZeugnisPruefung.warnungen(e, texte: [inhalt.sozial, inhalt.lav, inhalt.engagement, inhalt.bemerkungen] + inhalt.faecher.map(\.text),
                                             noten: n, schueler: schueler, klasse: klasse)
        // Vorschau nur, wenn neben dem Formular genug Platz ist (iPad hochkant: ausgeblendet statt überlappend).
        GeometryReader { geo in
        HStack(spacing: 0) {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                kopf(inhalt)
                if !warn.isEmpty { hinweise(warn) }
                bereich("Sozialverhalten", feld: "sozial", teil: Bausteine.sozial, beob: .sozialverhalten)
                bereich("Lern- und Arbeitsverhalten", feld: "lav", teil: Bausteine.lernArbeit, beob: .arbeitsverhalten)
                faecherKarte()
                engagementKarte()
                if !leg { bemerkungKarte() }
                rechnerKarte(rechnung, noten: n)
                if leg { zieleKarte() }
                if leg { gespraechKarte() }
            }
            .padding()
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
            if vorschauAn && geo.size.width >= 760 {
                Divider()
                VStack(spacing: 0) {
                    HStack {
                        Label("Vorschau", systemImage: "doc.richtext").font(.headline).foregroundStyle(.secondary)
                        Spacer()
                        Button { vorschauAn = false } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.borderless).foregroundStyle(.secondary).help("Vorschau ausblenden")
                    }
                    .padding(8)
                    PDFAnsicht(daten: vorschauDaten)
                }
                .frame(minWidth: 360, idealWidth: 520, maxWidth: 620)
                .background(Color.gray.opacity(0.12))
            }
        }
        }
        .quickLookPreview($vorschau)
        .onAppear {
            let g = store.zeugnis(klasse: klasse.id, schueler: schueler.id, art: art)
            e = g
            geladen = g
            vorschauErneuern(sofort: true)
        }
        .onChange(of: vorschauAn) { _, an in if an { vorschauErneuern(sofort: true) } }
        .onChange(of: e) { _, neu in
            vorschauErneuern(sofort: false)
            guard geladen != nil, neu != geladen else { return }
            speichern?.cancel()
            speichern = Task {
                try? await Task.sleep(nanoseconds: 700_000_000)
                guard !Task.isCancelled else { return }
                store.speichere(neu, in: \.zeugnisse)
            }
        }
        .onDisappear {
            speichern?.cancel()
            if let g = geladen, e != g { store.speichere(e, in: \.zeugnisse) }
        }
        .sheet(isPresented: $neuesFach) { fachWahl() }
    }

    /// Zeugnisvorschau beim Erstellen (kurz nach jeder Änderung neu gesetzt).
    private func vorschauErneuern(sofort: Bool) {
        guard vorschauAn else { return }
        vorschauTask?.cancel()
        vorschauTask = Task {
            if !sofort { try? await Task.sleep(nanoseconds: 600_000_000) }
            guard !Task.isCancelled else { return }
            let inhalt = store.zeugnisInhalt(e, klasse: klasse, schueler: schueler)
            if let url = ZeugnisPDF.pdf([inhalt], name: "Vorschau \(schueler.id.uuidString)") {
                vorschauDaten = try? Data(contentsOf: url)
            }
        }
    }

    // MARK: Kopf

    private func kopf(_ inhalt: ZeugnisInhalt) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(schueler.vorname) \(schueler.nachname)").font(.title2.bold())
                Text("\(art.rawValue) · Klasse \(klasse.name)" + (inhalt.geboren.map { " · geb. \($0)" } ?? " · Geburtsdatum fehlt"))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle(isOn: $vorschauAn) { Label("Vorschau", systemImage: "doc.richtext") }
                .toggleStyle(.button)
            Toggle("Fertig", isOn: Binding(get: { e.fertig ?? false }, set: { e.fertig = $0 ? true : nil }))
                .toggleStyle(.button)
            Menu {
                Button(leg ? "Protokoll (PDF)" : "Zeugnis (PDF)", systemImage: "doc.richtext") {
                    store.speichere(e, in: \.zeugnisse); geladen = e
                    vorschau = ZeugnisPDF.pdf([store.zeugnisInhalt(e, klasse: klasse, schueler: schueler)],
                                              name: "\(art.rawValue) \(schueler.nachname) \(schueler.vorname)")
                }
                Button("Ganzen Text kopieren", systemImage: "doc.on.doc") { Zwischenablage.kopiere(inhalt.gesamttext) }
                if leg {
                    Section("Druck auf DIN A3 (mittig falten)") {
                        Button("Protokoll", systemImage: "doc.on.doc") {
                            store.speichere(e, in: \.zeugnisse); geladen = e
                            vorschau = ZeugnisPDF.pdf([store.zeugnisInhalt(e, klasse: klasse, schueler: schueler)],
                                                      name: "LEG-Protokoll \(schueler.nachname) \(schueler.vorname)").flatMap(A3Bogen.falten)
                        }
                        Button("Rückmeldebogen für das Kind", systemImage: "face.smiling") {
                            store.speichere(e, in: \.zeugnisse); geladen = e
                            vorschau = LEGBogenPDF.pdf([store.legBogen(e, klasse: klasse, schueler: schueler, ich: false)],
                                                       name: "LEG-Rückmeldung \(schueler.nachname) \(schueler.vorname)").flatMap(A3Bogen.falten)
                        }
                        Button("Selbsteinschätzungsbogen", systemImage: "pencil.and.list.clipboard") {
                            vorschau = LEGBogenPDF.pdf([store.legBogen(e, klasse: klasse, schueler: schueler, ich: true)],
                                                       name: "LEG-Selbsteinschätzung \(schueler.nachname) \(schueler.vorname)").flatMap(A3Bogen.falten)
                        }
                    }
                }
            } label: { Label("PDF", systemImage: "square.and.arrow.up") }
                .fixedSize()
        }
    }

    private func hinweise(_ w: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(w, id: \.self) { Label($0, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Palette.kupfer) }
        }
        .font(.callout)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Palette.kupfer.opacity(0.1)))
    }

    // MARK: Bausteine

    private func stufe(_ tb: String) -> Binding<String?> {
        Binding(get: { e.stufen[tb] }, set: {
            e.stufen[tb] = $0
            if var w = e.wahl { w[tb] = nil; e.wahl = w.isEmpty ? nil : w }
            if var h = e.herkunft { h[tb] = nil; e.herkunft = h.isEmpty ? nil : h }
        })
    }

    private func wahl(_ tb: String) -> Binding<String?> {
        Binding(get: { e.wahl?[tb] }, set: { var w = e.wahl ?? [:]; w[tb] = $0; e.wahl = w })
    }

    private func zeile(_ titel: String, _ tb: String, feld: String) -> some View {
        StufenZeile(titel: titel, teilbereich: tb, auswahl: stufe(tb), wahl: wahl(tb), leg: leg,
                    jahrgang: klasse.jahrgang, sprache: sprache, praesens: art.praesens,
                    von: leg ? e.herkunft?[tb] : nil) { satz in
            // Von Hand geänderter Text: gewählten Kommentar anhängen, sonst entsteht der Text automatisch.
            if let alt = e.texte[feld] {
                e.texte[feld] = alt.trimmingCharacters(in: .whitespacesAndNewlines) + (alt.isEmpty ? "" : " ") + satz
            }
        }
    }

    private func feldText(_ feld: String) -> String {
        store.zeugnisText(e, feld, sprache: sprache, jahrgang: klasse.jahrgang)
    }

    private func textBinding(_ feld: String) -> Binding<String> {
        Binding(get: { feldText(feld) }, set: { e.texte[feld] = $0 })
    }

    private func textFeld(_ feld: String, platzhalter: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(platzhalter, text: textBinding(feld), axis: .vertical)
                .lineLimit(2...14)
                .textFieldStyle(.roundedBorder)
            HStack(spacing: 12) {
                if e.istGeaendert(feld) {
                    Label("Von Hand geändert", systemImage: "pencil").font(.caption).foregroundStyle(.secondary)
                    Button("Neu aus Bausteinen") { e.texte[feld] = nil }.font(.caption)
                }
                Spacer()
                Button {
                    Zwischenablage.kopiere(ZeugnisInhalt.absatz(feldText(feld),
                                                                       strich: store.zeugnisVorgaben.strichStrich))
                } label: { Label("Kopieren", systemImage: "doc.on.doc") }
                    .font(.caption).buttonStyle(.borderless)
            }
        }
    }

    private func bereich(_ titel: String, feld: String, teil: [Teilbereich], beob: SchuelerEintrag.Art) -> some View {
        let beobachtungen = store.doc.schuelerEintraege.aktiv
            .filter { $0.schueler == schueler.id && $0.art == beob }
            .sorted { $0.datum > $1.datum }
        return Karte(titel: titel, symbol: feld == "sozial" ? "person.2" : "brain.head.profile") {
            ForEach(teil) { t in
                zeile(t.name, t.id, feld: feld)
                if leg { vorschlaege(t.id) }
            }
            if !beobachtungen.isEmpty {
                DisclosureGroup("Beobachtungen aus dem Modul Schüler (\(beobachtungen.count))") {
                    ForEach(beobachtungen) { b in
                        HStack(alignment: .top) {
                            Text(b.datum.formatted(.dateTime.day(.twoDigits).month(.twoDigits))).foregroundStyle(.secondary)
                            Text(b.text)
                        }
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            textFeld(feld, platzhalter: "Kommentare oben auswählen oder selbst schreiben")
        }
    }

    // MARK: Fächer

    private func faecherKarte() -> some View {
        Karte(titel: "Fächer", symbol: "books.vertical") {
            ForEach(faecher, id: \.self) { f in fachZeile(f) }
            HStack {
                Button { neuesFach = true } label: { Label("Fach hinzufügen", systemImage: "plus") }
                Spacer()
                Text("Ø und Vorschlag aus der Notenverwaltung. Bei x,50 entscheidest du in pädagogischer Verantwortung.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func fachZeile(_ f: String) -> some View {
        let schnitt = store.zeugnisSchnitt(klasse: klasse, fach: f, schueler: schueler)
        let vorschlag = Zeugnis.vorschlag(schnitt)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(Zeugnis.fachName(f)).font(.headline)
                Spacer()
                if let schnitt {
                    Text("Ø \(NotenTabelle.zahl(schnitt))").foregroundStyle(.secondary).monospacedDigit()
                }
                Picker("Note", selection: Binding(get: { e.noten[f] }, set: { e.noten[f] = $0 })) {
                    Text(vorschlag.map { "Vorschlag: \($0)" } ?? "Keine Note").tag(String?.none)
                    ForEach(Zeugnis.notenWahl, id: \.self) { n in
                        Text(Int(n) != nil ? "\(n) – \(Zeugnis.notenWort(n))" : n).tag(String?.some(n))
                    }
                }
                .pickerStyle(.menu).fixedSize().labelsHidden()
                Menu {
                    Button("Aus diesem Zeugnis entfernen", systemImage: "minus.circle", role: .destructive) {
                        e.ohneFaecher = (e.ohneFaecher ?? []) + [f]
                        e.faecher?.removeAll { $0 == f }
                        e.noten[f] = nil
                    }
                } label: { Image(systemName: "ellipsis.circle") }
                    .menuStyle(.button).buttonStyle(.borderless).fixedSize()
            }
            if let ks = Bausteine.kompetenzen[f] {
                ForEach(Array(ks.enumerated()), id: \.offset) { i, k in
                    zeile(k, Bausteine.kompetenzID(f, i), feld: Bausteine.fachID(f))
                }
            } else {
                zeile("Bemerkung", Bausteine.fachID(f), feld: Bausteine.fachID(f))
            }
            if leg { fachBemerkungen(f) }
            textFeld(Bausteine.fachID(f), platzhalter: "Text zum Fach (optional)")
            Divider()
        }
    }

    private func fachWahl() -> some View {
        NavigationStack {
            List {
                let schon = Set(faecher)
                ForEach(Zeugnis.sortiert(Faecher.mitNoten.filter { !schon.contains($0) && $0 != "Klassenrat" }), id: \.self) { f in
                    Button(Zeugnis.fachName(f)) {
                        e.faecher = (e.faecher ?? []) + [f]
                        e.ohneFaecher?.removeAll { $0 == f }
                        neuesFach = false
                    }
                }
            }
            .navigationTitle("Fach hinzufügen")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { neuesFach = false } } }
        }
        .frame(minWidth: 320, minHeight: 420)
    }

    // MARK: Engagement und Bemerkungen

    private func anhaengen(_ text: String, an pfad: WritableKeyPath<ZeugnisEintrag, String>) {
        let t = sprache.setze(text)
        let alt = e[keyPath: pfad].trimmingCharacters(in: .whitespacesAndNewlines)
        e[keyPath: pfad] = alt.isEmpty ? t : alt + "\n" + t
    }

    private func engagementKarte() -> some View {
        Karte(titel: "Zusätzliches Engagement", symbol: "star") {
            TextField("Optional, z. B. Klassensprecher, Streitschlichter, AG", text: $e.engagement, axis: .vertical)
                .lineLimit(1...8).textFieldStyle(.roundedBorder)
            HStack {
                Menu {
                    ForEach(Bausteine.engagement, id: \.0) { m in
                        Button(m.0) { anhaengen(art.praesens ? m.1 : m.2, an: \.engagement) }
                    }
                    let eigene = store.eigeneBausteine.filter { $0.teilbereich == "engagement" }
                    if !eigene.isEmpty {
                        Divider()
                        ForEach(eigene) { b in Button(b.praesens) { anhaengen(b.text(praesens: art.praesens), an: \.engagement) } }
                    }
                } label: { Label("Muster einfügen", systemImage: "text.badge.plus") }
                    .fixedSize()
                Spacer()
                TextField("AG", text: $agName).textFieldStyle(.roundedBorder).frame(maxWidth: 200)
                Button("AG eintragen") { anhaengen(Bausteine.ag(agName, art: art), an: \.engagement); agName = "" }
            }
            Text("AGs ohne Wertung (JPW). Platzhalter in [eckigen Klammern] anpassen.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func bemerkungKarte() -> some View {
        Karte(titel: "Bemerkungen und Pflichtvermerke", symbol: "text.append") {
            TextField("Vermerke, z. B. Notenschutz, DaZ, Vorrücken", text: $e.bemerkungen, axis: .vertical)
                .lineLimit(1...10).textFieldStyle(.roundedBorder)
            HStack {
                Menu {
                    ForEach(Vermerke.alle) { v in
                        Button(v.titel) { anhaengen(store.vermerkText(v, praesens: art.praesens), an: \.bemerkungen) }
                    }
                } label: { Label("Vermerk einfügen", systemImage: "text.badge.plus") }
                    .fixedSize()
                Spacer()
                ForEach(vorschlaege(), id: \.id) { v in
                    Button("+ " + v.titel) { anhaengen(store.vermerkText(v, praesens: art.praesens), an: \.bemerkungen) }
                        .buttonStyle(.bordered).font(.caption)
                }
            }
            Text("Nachteilsausgleich wird nie erwähnt. Notenschutz: Jgst. 5–7 im Feld Lernentwicklung, Jgst. 8/9 unter den Noten.")
                .font(.caption).foregroundStyle(.secondary)
            if (klasse.jahrgang ?? 0) >= 9 && art != .zwischen && !klasse.istMZug {
                Picker("Gesamtnote der Projektprüfung", selection: $e.projektNote) {
                    Text("–").tag(Int?.none)
                    ForEach(1...6, id: \.self) { Text("\($0)").tag(Int?.some($0)) }
                }
                .pickerStyle(.menu).fixedSize()
            }
        }
    }

    /// Vermerke, die laut Schülerdaten und Rechner naheliegen und noch fehlen.
    private func vorschlaege() -> [Vermerk] {
        var ids: [String] = []
        if schueler.notenaussetzung == true {
            switch schueler.teilleistung {
            case .rs: ids.append("notenschutz.rs")
            case .ls: ids.append("notenschutz.ls")
            case .lrs: ids.append("notenschutz.lrs")
            default: break
            }
        }
        if noten.values.contains("i. L.") { ids.append("il") }
        if art == .jahres {
            let r = ZeugnisRechner.berechne(e, klasse: klasse, noten: noten)
            if (klasse.jahrgang ?? 0) <= 8 || klasse.istMZug, let ok = r.ergebnis { ids.append(ok ? "vorruecken" : "nichtVorruecken") }
            if (klasse.jahrgang ?? 0) >= 9, !klasse.istMZug, r.ergebnis == false { ids.append("berufsschule") }
            if (klasse.jahrgang ?? 0) >= 9, klasse.istMZug, r.ergebnis == true { ids.append("mzugAbschluss") }
        }
        return ids.compactMap(Vermerke.vermerk).filter { v in
            !e.bemerkungen.contains(sprache.setze(store.vermerkText(v, praesens: art.praesens)))
        }
    }

    // MARK: Rechner und Gefährdung

    private func rechnerKarte(_ r: Berechnung, noten: [String: String]) -> some View {
        Karte(titel: r.titel, symbol: "function") {
            ForEach(Array(r.weg.enumerated()), id: \.offset) { _, z in
                Text(z).font(.callout).frame(maxWidth: .infinity, alignment: .leading)
            }
            if let ok = r.ergebnis {
                Label(ok ? "erreicht" : "nicht erreicht", systemImage: ok ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .foregroundStyle(ok ? Palette.salbei : Palette.terrakotta).font(.headline)
            }
            if art == .zwischen || art == .leg {
                let vorschlag = ZeugnisRechner.gefaehrdungVorschlag(r, noten: noten)
                Divider()
                HStack {
                    Picker("Gefährdung", selection: Binding(get: { e.gefaehrdung ?? .keine },
                                                           set: { e.gefaehrdung = $0 == .keine ? nil : $0 })) {
                        ForEach(Gefaehrdung.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.menu).fixedSize()
                    if vorschlag != (e.gefaehrdung ?? .keine) {
                        Button("Vorschlag: \(vorschlag.rawValue)") { e.gefaehrdung = vorschlag == .keine ? nil : vorschlag }
                            .buttonStyle(.bordered).font(.caption)
                    }
                }
                if let s = e.gefaehrdung?.satz(jahrgang: klasse.jahrgang) { Text(s).font(.callout).italic() }
                if (klasse.jahrgang ?? 0) >= 9, e.gefaehrdung != nil {
                    Label("Jgst. 9: Zusätzlich ein gesondertes Schreiben an die Erziehungsberechtigten (MSO § 18 Abs. 7).",
                          systemImage: "envelope").font(.caption).foregroundStyle(Palette.kupfer)
                }
            }
            Text("Hinweis: Die Entscheidung bleibt bei Klassenleitung und Lehrerkonferenz.").font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Lernentwicklungsgespräch

    /// Vorschläge der Fachlehrkräfte zu einem Teilbereich des Verhaltens; Antippen übernimmt das Kreuz.
    @ViewBuilder private func vorschlaege(_ tb: String) -> some View {
        let vs = (e.beitraege ?? []).compactMap { z in z.stufen[tb].map { (name: z.lehrkraft, stufe: $0) } }
            .sorted { $0.name < $1.name }
        if !vs.isEmpty {
            HStack(spacing: 6) {
                Text("Vorschläge:").font(.caption).foregroundStyle(.secondary)
                    .frame(width: 170, alignment: .trailing)
                ForEach(vs, id: \.name) { v in
                    Button("\(v.name): \(LEGZuarbeit.stufenName(v.stufe))") {
                        e.stufen[tb] = v.stufe
                        if var w = e.wahl { w[tb] = nil; e.wahl = w.isEmpty ? nil : w }
                        var h = e.herkunft ?? [:]; h[tb] = v.name; e.herkunft = h
                    }
                    .buttonStyle(.bordered).font(.caption)
                }
                Spacer(minLength: 0)
            }
        }
    }

    /// Kurzbemerkungen der Fachlehrkräfte zu einem Fach; „Übernehmen“ hängt sie an den Fachtext an.
    @ViewBuilder private func fachBemerkungen(_ f: String) -> some View {
        let bs = (e.beitraege ?? []).compactMap { z in z.bemerkungen[f].map { (name: z.lehrkraft, text: $0) } }
        ForEach(bs, id: \.name) { b in
            HStack(alignment: .firstTextBaseline) {
                Text("\(b.name): ").font(.caption.weight(.semibold)) + Text(b.text).font(.caption)
                Spacer()
                Button("Übernehmen") {
                    let alt = feldText(Bausteine.fachID(f)).trimmingCharacters(in: .whitespacesAndNewlines)
                    e.texte[Bausteine.fachID(f)] = alt.isEmpty ? b.text : alt + " " + b.text
                }
                .buttonStyle(.borderless).font(.caption)
            }
            .foregroundStyle(.secondary)
        }
    }

    private func gespraechKarte() -> some View {
        Karte(titel: "Gespräch", symbol: "person.3") {
            TextField("Teilnehmende (leer: \(schueler.vorname) \(schueler.nachname), Erziehungsberechtigte, Klassenleitung)",
                      text: Binding(get: { e.teilnehmende ?? "" }, set: { e.teilnehmende = $0.isEmpty ? nil : $0 }), axis: .vertical)
                .lineLimit(1...4).textFieldStyle(.roundedBorder)
            HStack {
                DatePicker("Gespräch am", selection: Binding(get: { e.gespraech ?? store.zeugnisDatum(.leg) },
                                                             set: { e.gespraech = $0 }), displayedComponents: .date)
                    .fixedSize()
                if e.gespraech != nil {
                    Button("Zeugnisdatum verwenden") { e.gespraech = nil }.font(.caption)
                }
                Spacer()
            }
            Text("Teilnehmende einzeln mit Funktion, z. B. „Mutter“, „Fachlehrkraft Mathematik“ (MSO § 18 Abs. 9).")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func zieleKarte() -> some View {
        Karte(titel: "Zielvereinbarung (1 bis 3 Ziele, Ich-Form)", symbol: "target") {
            ForEach(Array((e.ziele ?? []).enumerated()), id: \.element.id) { i, _ in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Ziel \(i + 1)").font(.headline)
                        Spacer()
                        Button(role: .destructive) { e.ziele?.remove(at: i) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                    }
                    TextField("Mein Ziel", text: zielText(i, \.ziel), axis: .vertical).textFieldStyle(.roundedBorder)
                    TextField("So erreiche ich es", text: zielText(i, \.weg), axis: .vertical).textFieldStyle(.roundedBorder)
                    TextField("Dabei hilft mir (Lehrkraft/Eltern)", text: zielText(i, \.hilfe), axis: .vertical).textFieldStyle(.roundedBorder)
                    DatePicker("Überprüfung bis", selection: Binding(get: { e.ziele?[i].bis ?? Tag.plus(Date(), 42) },
                                                                    set: { e.ziele?[i].bis = $0 }), displayedComponents: .date)
                }
            }
            if (e.ziele ?? []).count < 3 {
                Button { e.ziele = (e.ziele ?? []) + [LEGZiel()] } label: { Label("Ziel hinzufügen", systemImage: "plus") }
            }
        }
    }

    private func zielText(_ i: Int, _ k: WritableKeyPath<LEGZiel, String>) -> Binding<String> {
        Binding(get: { (e.ziele ?? []).indices.contains(i) ? e.ziele![i][keyPath: k] : "" },
                set: { if (e.ziele ?? []).indices.contains(i) { e.ziele![i][keyPath: k] = $0 } })
    }
}

/// Kommentar-Auswahl eines Teilbereichs als Dropdown: alle Kommentare aller Stufen, davor die Note grau,
/// der Schülername als Platzhalter. Antippen überträgt den Kommentar ins Zeugnis.
struct StufenZeile: View {
    let titel: String
    let teilbereich: String
    @Binding var auswahl: String?
    @Binding var wahl: String?
    let leg: Bool
    let jahrgang: Int?
    let sprache: ZeugnisSprache
    let praesens: Bool
    /// LEG: Lehrkraft, deren Einschätzung übernommen wurde (grau unter dem Titel).
    var von: String? = nil
    /// Wird nach der Auswahl mit dem fertigen Satz aufgerufen (z. B. um ihn an einen von Hand geänderten Text anzuhängen).
    var gewaehlt: ((String) -> Void)? = nil
    @EnvironmentObject private var store: SyncStore
    @State private var offen = false

    private var stufen: [(String, String)] {
        leg ? LEGZuarbeit.stufenWahl
            : Bausteine.stufen.map { ($0, $0) }
    }

    private var aktiv: Kommentar? {
        guard let st = auswahl else { return nil }
        let liste = store.kommentare(teilbereich, stufe: st, jahrgang: jahrgang)
        return liste.first { $0.id == wahl } ?? liste.first
    }

    private func name(_ st: String) -> String { stufen.first { $0.0 == st }?.1 ?? st }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(titel).font(.callout.weight(.medium))
                if let von { Text("von \(von)").font(.caption2).foregroundStyle(.secondary) }
            }
            .frame(width: 170, alignment: .leading)
            Button { offen = true } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let st = auswahl {
                        Text(name(st)).monospacedDigit().foregroundStyle(.secondary)
                            .frame(minWidth: leg ? 96 : 22, alignment: .leading)
                        Text(aktiv.map { sprache.platzhalter($0.text(praesens)) } ?? "–")
                            .lineLimit(2).multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text("Kommentar wählen …").foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.secondary)
                }
                .font(.callout)
                .padding(.vertical, 6).padding(.horizontal, 10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.1)))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $offen, arrowEdge: .bottom) { liste }
        }
        .padding(.vertical, 1)
    }

    private var liste: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Button {
                        auswahl = nil
                        offen = false
                    } label: {
                        Text("Keine Angabe").foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6).padding(.horizontal, 10).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    ForEach(stufen, id: \.0) { st, stName in
                        let kommentare = store.kommentare(teilbereich, stufe: st, jahrgang: jahrgang)
                        if !kommentare.isEmpty { Divider() }
                        ForEach(kommentare) { k in
                            let an = auswahl == st && aktiv?.id == k.id
                            Button {
                                auswahl = st
                                wahl = k.id
                                gewaehlt?(sprache.setze(k.text(praesens)))
                                offen = false
                            } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Text(stName).monospacedDigit().foregroundStyle(.secondary)
                                        .frame(width: leg ? 96 : 22, alignment: .leading)
                                    Text(sprache.platzhalter(k.text(praesens)))
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    if k.quelle == .eigen {
                                        Text(k.quelle.rawValue).font(.caption2).foregroundStyle(.tertiary)
                                    }
                                }
                                .font(.callout)
                                .padding(.vertical, 6).padding(.horizontal, 10)
                                .background(an ? Color.accentColor.opacity(0.15) : Color.clear)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .id(st + k.id)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .onAppear { if let st = auswahl, let k = aktiv { proxy.scrollTo(st + k.id, anchor: .center) } }
        }
        .frame(width: 580, height: 460)
    }
}

/// Zeigt ein PDF (Zeugnisvorschau).
#if os(iOS)
struct PDFAnsicht: UIViewRepresentable {
    let daten: Data?
    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.displayMode = .singlePageContinuous
        return v
    }
    func updateUIView(_ v: PDFView, context: Context) {
        guard let daten, daten != context.coordinator.letzte else { return }
        context.coordinator.letzte = daten
        v.document = PDFDocument(data: daten)
    }
    func makeCoordinator() -> Merker { Merker() }
    final class Merker { var letzte: Data? }
}
#else
struct PDFAnsicht: NSViewRepresentable {
    let daten: Data?
    func makeNSView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.displayMode = .singlePageContinuous
        return v
    }
    func updateNSView(_ v: PDFView, context: Context) {
        guard let daten, daten != context.coordinator.letzte else { return }
        context.coordinator.letzte = daten
        v.document = PDFDocument(data: daten)
    }
    func makeCoordinator() -> Merker { Merker() }
    final class Merker { var letzte: Data? }
}
#endif

// MARK: - Vorgaben und eigene Bausteine

struct ZeugnisVorgabenView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State private var v = ZeugnisVorgaben()
    @State private var bearbeiten: ZeugnisBaustein?

    var body: some View {
        NavigationStack {
            Form {
                Section("Schule") {
                    TextField("Schule", text: $v.schule)
                    TextField("Ort", text: $v.ort)
                    TextField("Schulleitung (Name)", text: $v.schulleitung)
                    TextField("Klassenleitung (Name)", text: $v.klassenleitung)
                }
                Section {
                    ForEach([ZeugnisArt.zwischen, .leg, .jahres, .abschluss]) { a in
                        DatePicker(a.rawValue, selection: Binding(
                            get: { v.datum[a.rawValue].map(Tag.parse) ?? ZeugnisTermine.standardDatum(a) },
                            set: { v.datum[a.rawValue] = Tag.iso($0) }), displayedComponents: .date)
                    }
                } header: { Text("Zeugnisdatum") } footer: {
                    Text("Zwischenzeugnis: letzter Unterrichtstag der 2. vollen Unterrichtswoche im Februar (19.02.2027). Jahreszeugnis: letzter Unterrichtstag (30.07.2027).")
                }
                Section {
                    Toggle("Nach jedem Absatz „-/-“", isOn: $v.strichStrich)
                } footer: {
                    Text("JPW-Vorgabe. Laut Zeugnismuster (Nr. 1.2) ist „-/-“ nicht mehr erforderlich.")
                }
                Section {
                    ForEach(store.eigeneBausteine.sorted { ($0.teilbereich, $0.stufe) < ($1.teilbereich, $1.stufe) }) { b in
                        Button { bearbeiten = b } label: {
                            VStack(alignment: .leading) {
                                Text(name(b.teilbereich) + (b.teilbereich.hasPrefix("vermerk.") || b.teilbereich == "engagement" ? "" : " · Stufe \(b.stufe)"))
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(b.praesens).lineLimit(2)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    Button { bearbeiten = ZeugnisBaustein(teilbereich: "sv.verantwortung", stufe: "2", praesens: "") } label: {
                        Label("Eigenen Baustein anlegen", systemImage: "plus")
                    }
                } header: { Text("Eigene Bausteine") } footer: {
                    Text("Platzhalter: [N] Name/Pronomen (wechselt ab), [D] dasselbe im Dativ, [er], [ihm], [ihn], [sein]e. Auch der Wortlaut eines Vermerks lässt sich hier anpassen.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Zeugnisse")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { store.setzeZeugnisVorgaben(v); dismiss() }
                }
            }
            .onAppear { v = store.zeugnisVorgaben }
            .sheet(item: $bearbeiten) { b in BausteinBearbeiten(b: b) }
        }
        .frame(minWidth: 520, minHeight: 560)
    }

    private func name(_ tb: String) -> String {
        if tb.hasPrefix("vermerk."), let v = Vermerke.vermerk(String(tb.dropFirst(8))) { return "Vermerk: " + v.titel }
        return Bausteine.alleTeilbereiche.first { $0.id == tb }?.name ?? tb
    }
}

struct BausteinBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var b: ZeugnisBaustein

    var body: some View {
        NavigationStack {
            Form {
                Picker("Bereich", selection: $b.teilbereich) {
                    ForEach(Bausteine.alleTeilbereiche, id: \.id) { Text($0.name).tag($0.id) }
                    Section("Vermerke") {
                        ForEach(Vermerke.alle) { Text("Vermerk: " + $0.titel).tag("vermerk." + $0.id) }
                    }
                }
                .onChange(of: b.teilbereich) { _, neu in
                    if neu.hasPrefix("vermerk."), b.praesens.isEmpty, let v = Vermerke.vermerk(String(neu.dropFirst(8))) {
                        b.praesens = v.text.0; b.praeteritum = v.text.1
                    }
                }
                if !b.teilbereich.hasPrefix("vermerk.") && b.teilbereich != "engagement" {
                    Picker("Stufe", selection: $b.stufe) { ForEach(Bausteine.stufen, id: \.self) { Text($0).tag($0) } }
                }
                Section("Präsens (Zwischenzeugnis)") {
                    TextField("z. B. [N] hilft Mitschülern bereitwillig.", text: $b.praesens, axis: .vertical).lineLimit(2...6)
                }
                Section("Präteritum (Jahres- und Abschlusszeugnis)") {
                    TextField("z. B. [N] half Mitschülern bereitwillig.", text: $b.praeteritum, axis: .vertical).lineLimit(2...6)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Baustein")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") { store.speichere(b, in: \.zeugnisBausteine); dismiss() }
                        .disabled(b.praesens.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                ToolbarItem(placement: .destructiveAction) {
                    Button("Löschen", role: .destructive) { store.loesche(b, in: \.zeugnisBausteine); dismiss() }
                }
            }
        }
        .frame(minWidth: 480, minHeight: 420)
    }
}
