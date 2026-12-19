import SwiftUI

/// Schülerarbeiten aus den Schüler-Spaces im ByCS-Drive nacheinander korrigieren.
/// Die korrigierte Fassung ersetzt das Original (ByCS-Drive hebt frühere Versionen auf).
struct KorrekturView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var spaces: [DriveSpace] = []
    @State private var fehler: String?
    @State private var laedt = true
    @AppStorage("v2.korrKlasse") private var klasse = ""
    @State private var pfad: [String] = []
    @State private var eintraege: [DriveEintrag] = []
    @State private var ordnerLaedt = false
    @State private var datei: String?
    @State private var gestartet = false
    @AppStorage("v2.korrFach") private var notenFach = ""
    @State private var notenArt: Note.Art = .probe

    private var klassen: [String] {
        Array(Set(spaces.compactMap(\.klasse))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
    private var schueler: [DriveSpace] {
        spaces.filter { $0.klasse == klasse }.sorted { $0.schueler.localizedStandardCompare($1.schueler) == .orderedAscending }
    }

    @Environment(\.imOrt) private var imOrt

    var body: some View {
        NavHuelle {
            Group {
                if gestartet, let datei {
                    KorrekturSitzung(schueler: schueler, datei: datei, klasse: klasse,
                                     notenFach: notenFach, notenArt: notenArt)
                } else {
                    auswahl
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .navigationTitle(gestartet ? (datei.map { ($0 as NSString).lastPathComponent } ?? "Korrigieren") : "Korrigieren")
            .toolbar {
                if gestartet || !imOrt {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(gestartet ? "Andere Datei" : "Schließen") {
                            if gestartet { gestartet = false } else { dismiss() }
                        }
                    }
                }
                if gestartet && !imOrt {
                    ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
                }
            }
        }
        .task { await spacesLaden() }
        #if os(iOS)
        .statusBarHidden(gestartet)
        .persistentSystemOverlays(gestartet ? .hidden : .automatic)
        #endif
        #if os(macOS)
        .frame(minWidth: 1000, idealWidth: 1280, minHeight: 700, idealHeight: 860)
        #endif
    }

    private func spacesLaden() async {
        laedt = true
        defer { laedt = false }
        do {
            spaces = try await DriveAPI.spaces()
            fehler = nil
            if !klassen.contains(klasse) { klasse = klassen.first ?? "" }
            await ordnerLaden()
        } catch { fehler = error.localizedDescription }
    }

    private func ordnerLaden() async {
        guard let erster = schueler.first else { eintraege = []; return }
        ordnerLaedt = true
        defer { ordnerLaedt = false }
        do {
            eintraege = (try await DriveAPI.liste(erster, pfad.joined(separator: "/")) ?? [])
                .sorted { ($0.ordner ? 0 : 1, $0.name.lowercased()) < ($1.ordner ? 0 : 1, $1.name.lowercased()) }
        } catch { fehler = error.localizedDescription }
    }

    @ViewBuilder private var auswahl: some View {
        if laedt {
            ProgressView("ByCS-Drive wird gelesen …").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let fehler, spaces.isEmpty {
            ContentUnavailableView {
                Label("Keine Verbindung", systemImage: "exclamationmark.icloud")
            } description: {
                Text(fehler)
            } actions: {
                Button("Erneut versuchen") { Task { await spacesLaden() } }
            }
        } else if klassen.isEmpty {
            ContentUnavailableView("Keine Schüler-Ordner", systemImage: "person.3",
                                   description: Text("Im ByCS-Drive gibt es keine Schüler-Spaces („Klasse – Name“). Lege sie unter Einstellungen → „ByCS-Drive & Abgleich“ an."))
        } else {
            Form {
                Section {
                    Picker("Klasse", selection: Binding(get: { klasse }, set: { klasse = $0; pfad = []; datei = nil
                        Task { await ordnerLaden() } })) {
                        ForEach(klassen, id: \.self) { k in
                            Text("\(k) · \(spaces.filter { $0.klasse == k }.count) Schüler").tag(k)
                        }
                    }
                    .pickerStyle(.menu)
                }
                Section {
                    HStack {
                        Button { pfad.removeLast(); datei = nil; Task { await ordnerLaden() } } label: {
                            Label("Zurück", systemImage: "chevron.left")
                        }
                        .disabled(pfad.isEmpty)
                        .buttonStyle(.borderless)
                        Text(pfad.isEmpty ? "Schüler-Ordner" : pfad.joined(separator: " › ")).foregroundStyle(.secondary).lineLimit(1)
                        Spacer()
                        if ordnerLaedt { ProgressView().controlSize(.small) }
                    }
                    if eintraege.isEmpty && !ordnerLaedt { Text("Dieser Ordner ist leer.").foregroundStyle(.secondary) }
                    ForEach(eintraege) { e in
                        let voll = (pfad + [e.name]).joined(separator: "/")
                        Button {
                            if e.ordner { pfad.append(e.name); datei = nil; Task { await ordnerLaden() } }
                            else if KorrekturDatei.unterstuetzt(e.name) { datei = voll }
                        } label: {
                            HStack {
                                Image(systemName: e.ordner ? "folder.fill" : (KorrekturDatei.istPDF(e.name) ? "doc.richtext" : "photo"))
                                    .foregroundStyle(e.ordner ? Color.accentColor : Color.secondary)
                                Text(e.name).foregroundStyle(e.ordner || KorrekturDatei.unterstuetzt(e.name) ? Color.primary : Color.secondary)
                                Spacer()
                                if e.ordner { Image(systemName: "chevron.right").foregroundStyle(.tertiary) }
                                else if datei == voll { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Ordner und Datei")
                } footer: {
                    Text("Gezeigt wird der Ordner des ersten Schülers. Die gleiche Datei wird dann bei allen Schülern der Klasse geöffnet. Korrigieren geht mit PDFs und Fotos.")
                }
                Section {
                    Picker("Note eintragen in", selection: $notenFach) {
                        Text("Keine Note").tag("")
                        ForEach(Faecher.mitNoten, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu)
                    if !notenFach.isEmpty {
                        Picker("Art", selection: $notenArt) {
                            ForEach(Note.Art.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                } header: {
                    Text("Note (optional)")
                } footer: {
                    Text("Mit Fach legt die App einen Leistungsnachweis in der Notenverwaltung an. Klasse und Schüler werden über ihre Namen zugeordnet.")
                }
                Section {
                    Button {
                        gestartet = true
                    } label: {
                        Label("Korrigieren starten (\(schueler.count) Schüler)", systemImage: "pencil.and.scribble")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(datei == nil)
                }
            }
            .formStyle(.grouped)
        }
    }
}

/// Schüler für Schüler: Liste links, Arbeit rechts.
struct KorrekturSitzung: View {
    @EnvironmentObject private var store: SyncStore
    let schueler: [DriveSpace]
    let datei: String
    let klasse: String
    let notenFach: String
    let notenArt: Note.Art

    enum Status { case pruefe, fehlt, abgegeben, korrigiert }

    @State private var status: [String: Status] = [:]
    @State private var index = 0
    @State private var original: Data?
    @State private var seiten: [KorrekturSeite] = []
    @State private var marken: [SeitenMarken] = []
    @State private var verlauf: [[SeitenMarken]] = []
    @State private var laedt = false
    @State private var speichert = false
    @State private var meldung: String?
    @State private var werkzeug: KorrekturWerkzeug = .stift
    @State private var farbe: Color = .red
    @State private var sticker = "✓"
    @State private var note = 0
    @State private var noteGeaendert = false
    @State private var nachweis: Leistungsnachweis?
    #if os(iOS)
    /// Apple-Pencil-Zeichnungen je Seite.
    @State private var stift: [StiftSeite] = []
    @State private var stiftGeaendert = false
    /// Schülerliste am iPad ein-/ausblenden (Vollbild für die Arbeit).
    @State private var listeZeigen = false
    #else
    private let stiftGeaendert = false
    #endif

    private static let sticker = ["✓", "✗", "★", "👍", "😊", "?", "Super!", "Sehr gut!", "Gut gemacht!", "Sauber gearbeitet!",
                                  "Bitte verbessern!", "Unvollständig", "Rechtschreibung!", "Genauer lesen!"]
    private static let farben: [Color] = [.red, .green, .blue, .black]

    private var schluessel: String { "v2.korrigiert" }
    @State private var markiert: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "v2.korrFehlt") ?? [])
    private func mKey(_ s: DriveSpace) -> String { s.id + "|" + datei }
    private func istMarkiert(_ s: DriveSpace) -> Bool { markiert.contains(mKey(s)) }

    /// Arbeit von Hand als „fehlt“ markieren (z. B. leer abgegeben) oder die Markierung aufheben.
    private func fehltUmschalten(_ s: DriveSpace) {
        if istMarkiert(s) {
            markiert.remove(mKey(s))
            if s.id == schueler[safe: index]?.id {
                status[s.id] = seiten.isEmpty ? .fehlt : .abgegeben
                if meldung == "Als fehlt markiert" { meldung = nil }
            } else {
                status[s.id] = .abgegeben
                Task { await statusPruefen() }
            }
        } else {
            markiert.insert(mKey(s))
            status[s.id] = .fehlt
            if s.id == schueler[safe: index]?.id { meldung = "Als fehlt markiert" }
        }
        UserDefaults.standard.set(Array(markiert), forKey: "v2.korrFehlt")
    }
    private func gespeicherteEtags() -> [String: String] {
        UserDefaults.standard.dictionary(forKey: schluessel) as? [String: String] ?? [:]
    }
    private func merkeEtag(_ s: DriveSpace, _ etag: String?) {
        var d = gespeicherteEtags()
        d[s.id + "|" + datei] = etag ?? "?"
        UserDefaults.standard.set(d, forKey: schluessel)
    }

    private var ordner: String { (datei as NSString).deletingLastPathComponent }
    private var name: String { (datei as NSString).lastPathComponent }
    private var geaendert: Bool { !verlauf.isEmpty || stiftGeaendert || noteGeaendert }

    var body: some View {
        HStack(spacing: 0) {
            #if os(iOS)
            if listeZeigen {
                liste.frame(width: 250).transition(.move(edge: .leading))
                Divider()
            }
            #else
            liste.frame(width: 250)
            Divider()
            #endif
            VStack(spacing: 0) {
                werkzeugleiste
                Divider()
                arbeit
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        // Leiste immer oben, auch solange die Arbeit noch lädt (Wunsch Manu).
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task { await statusPruefen(); await laden() }
        .onKeyPress(.rightArrow) { Task { await wechseln(+1) }; return .handled }
        .onKeyPress(.leftArrow) { Task { await wechseln(-1) }; return .handled }
    }

    // MARK: Liste

    private var liste: some View {
        List {
            Section {
                ForEach(Array(schueler.enumerated()), id: \.element.id) { i, s in
                    Button { Task { await gehe(zu: i) } } label: {
                        HStack(spacing: 8) {
                            punkt(status[s.id] ?? .pruefe)
                            Text(s.schueler).lineLimit(1)
                            Spacer()
                        }
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(i == index ? Color.accentColor.opacity(0.15) : Color.clear)
                    .contextMenu {
                        Button(istMarkiert(s) ? "Markierung „fehlt“ aufheben" : "Als fehlt markieren",
                               systemImage: "xmark.circle") { fehltUmschalten(s) }
                    }
                }
            } header: {
                Text("Klasse \(klasse)")
            } footer: {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) { punkt(.abgegeben); Text("abgegeben") }
                    HStack(spacing: 4) { punkt(.korrigiert); Text("korrigiert") }
                    HStack(spacing: 4) { punkt(.fehlt); Text("fehlt") }
                }
                .font(.caption)
            }
        }
    }

    private func punkt(_ s: Status) -> some View {
        let f: Color = switch s {
        case .pruefe: .secondary.opacity(0.4)
        case .fehlt: .red
        case .abgegeben: .blue
        case .korrigiert: .green
        }
        return Circle().fill(f).frame(width: 10, height: 10)
    }

    // MARK: Werkzeuge

    private var werkzeugleiste: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                #if os(iOS)
                Button { withAnimation { listeZeigen.toggle() } } label: {
                    Label("Schülerliste", systemImage: "sidebar.left")
                }
                .help("Schülerliste ein- oder ausblenden")
                if let s = schueler[safe: index] {
                    Text(s.schueler).font(.headline).lineLimit(1)
                    Text("\(index + 1)/\(schueler.count)").font(.caption).foregroundStyle(.secondary)
                }
                Divider().frame(height: 22)
                #else
                Picker("Werkzeug", selection: $werkzeug) {
                    ForEach(KorrekturWerkzeug.allCases) { w in
                        Label(w.rawValue, systemImage: w.symbol).labelStyle(.iconOnly).tag(w)
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()
                .help("Blättern · Stift · Marker · Radierer · Text · Sticker")
                HStack(spacing: 6) {
                    ForEach(Self.farben, id: \.self) { f in
                        Button { farbe = f } label: {
                            Circle().fill(f).frame(width: 22, height: 22)
                                .overlay(Circle().stroke(Color.primary, lineWidth: farbe == f ? 2.5 : 0).padding(-3))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Menu {
                    ForEach(Self.sticker, id: \.self) { s in
                        Button(s) { sticker = s; werkzeug = .sticker }
                    }
                } label: { Label(sticker, systemImage: "star.bubble") }
                    .fixedSize()
                Button { if let v = verlauf.popLast() { marken = v } } label: { Label("Rückgängig", systemImage: "arrow.uturn.backward") }
                    .disabled(verlauf.isEmpty)
                Divider().frame(height: 22)
                #endif
                if !notenFach.isEmpty {
                    Picker("Note", selection: Binding(get: { note }, set: { note = $0; noteGeaendert = true })) {
                        Text("Note –").tag(0)
                        ForEach(1...6, id: \.self) { Text("Note \($0)").tag($0) }
                    }
                    .pickerStyle(.menu)
                    .fixedSize()
                }
                if let s = schueler[safe: index] {
                    Button { fehltUmschalten(s) } label: {
                        Label(istMarkiert(s) ? "Fehlt" : "Als fehlt markieren",
                              systemImage: istMarkiert(s) ? "xmark.circle.fill" : "xmark.circle")
                    }
                    .tint(.red)
                    .help("Arbeit als fehlend markieren, z. B. wenn nichts oder leer abgegeben wurde")
                }
                Button { Task { await wechseln(-1) } } label: { Label("Vorheriger", systemImage: "chevron.left") }
                    .disabled(index == 0 || speichert)
                Button { Task { await speichernUndWeiter() } } label: {
                    if speichert { ProgressView().controlSize(.small) }
                    else { Label(geaendert ? "Speichern und weiter" : "Weiter", systemImage: "chevron.right") }
                }
                .buttonStyle(.borderedProminent)
                .disabled(speichert || laedt)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
        }
    }

    // MARK: Arbeit

    @ViewBuilder private var arbeit: some View {
        if schueler.isEmpty {
            ContentUnavailableView("Keine Schüler", systemImage: "person.3")
        } else if laedt {
            ProgressView("Arbeit wird geladen …").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let meldung, seiten.isEmpty {
            ContentUnavailableView(schueler[index].schueler, systemImage: "doc.questionmark", description: Text(meldung))
        } else {
            #if os(iOS)
            if let original {
                StiftKorrektur(original: original, name: name, seiten: seiten, zeichnungen: $stift) { stiftGeaendert = true }
                    .id(schueler[index].id)
                    .overlay(alignment: .top) {
                        if let meldung {
                            Text(meldung).font(.caption).padding(.horizontal, 10).padding(.vertical, 4)
                                .background(.regularMaterial, in: Capsule()).padding(8)
                        }
                    }
                    .ignoresSafeArea(edges: .bottom)
            } else {
                ProgressView("Arbeit wird geladen …").frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            #else
            VStack(spacing: 0) {
                HStack {
                    Text(schueler[index].schueler).font(.headline)
                    Text("· \(index + 1) von \(schueler.count)").foregroundStyle(.secondary)
                    Spacer()
                    if let meldung { Text(meldung).font(.caption).foregroundStyle(.secondary) }
                }
                .padding(.horizontal, 14).padding(.vertical, 6)
                KorrekturFlaeche(seiten: seiten, marken: $marken, verlauf: $verlauf,
                                 werkzeug: werkzeug, farbe: farbe, sticker: sticker)
            }
            #endif
        }
    }

    // MARK: Abläufe

    private func statusPruefen() async {
        let gespeichert = gespeicherteEtags()
        for s in schueler {
            if istMarkiert(s) { status[s.id] = .fehlt; continue }
            do {
                let liste = try await DriveAPI.liste(s, ordner) ?? []
                if let e = liste.first(where: { $0.name == name }) {
                    let g = gespeichert[s.id + "|" + datei]
                    status[s.id] = (g != nil && (g == e.etag || g == "?")) ? .korrigiert : .abgegeben
                } else {
                    status[s.id] = .fehlt
                }
            } catch {
                status[s.id] = .fehlt
            }
        }
    }

    private func laden() async {
        guard index < schueler.count else { return }
        let s = schueler[index]
        laedt = true
        meldung = nil
        seiten = []; marken = []; verlauf = []; original = nil
        #if os(iOS)
        stift = []; stiftGeaendert = false
        #endif
        defer { laedt = false }
        noteLaden(s)
        do {
            let d = try await DriveAPI.laden(s, datei)
            let sz = KorrekturDatei.seiten(aus: d, name: name)
            guard !sz.isEmpty else { meldung = "Die Datei lässt sich nicht öffnen."; return }
            original = d
            seiten = sz
            marken = Array(repeating: SeitenMarken(), count: sz.count)
            #if os(iOS)
            stift = Array(repeating: StiftSeite(), count: sz.count)
            #endif
            if istMarkiert(s) { meldung = "Als fehlt markiert" }
            else if status[s.id] == .korrigiert { meldung = "Schon korrigiert" }
        } catch DriveFehler.http(404, _) {
            meldung = "Keine Abgabe: Die Datei fehlt im Ordner dieses Schülers."
            status[s.id] = .fehlt
        } catch {
            meldung = error.localizedDescription
        }
    }

    private func gehe(zu i: Int) async {
        guard i != index, i >= 0, i < schueler.count, !speichert else { return }
        if geaendert { await speichern() }
        index = i
        await laden()
    }

    private func wechseln(_ d: Int) async { await gehe(zu: index + d) }

    private func speichernUndWeiter() async {
        if geaendert { await speichern() }
        if let n = (index + 1..<schueler.count).first(where: { status[schueler[$0].id] != .fehlt }) ?? (index + 1 < schueler.count ? index + 1 : nil) {
            index = n
            await laden()
        }
    }

    private func speichern() async {
        guard index < schueler.count else { return }
        let s = schueler[index]
        speichert = true
        defer { speichert = false }
        if !verlauf.isEmpty || stiftGeaendert, let original {
            var stiftBilder: [CGImage?] = []
            #if os(iOS)
            // PDF: doppelte Auflösung der Seite; Foto: Pixelbreite des Fotos
            let pdf = KorrekturDatei.istPDF(name)
            stiftBilder = stift.enumerated().map { i, st in
                let b = i < seiten.count ? seiten[i].groesse.width : st.flaeche.width
                return st.bild(breite: pdf ? b * 2 : CGFloat(seiten.first?.bild.width ?? Int(b)))
            }
            #endif
            guard let erg = KorrekturDatei.ergebnis(original: original, name: name, seiten: seiten, marken: marken,
                                                    stiftBilder: stiftBilder) else {
                meldung = "Die korrigierte Fassung konnte nicht erstellt werden."
                return
            }
            let (daten, typ) = erg
            do {
                let etag = try await DriveAPI.speichern(s, datei, daten, typ: typ)
                merkeEtag(s, etag)
                status[s.id] = .korrigiert
                verlauf = []
                #if os(iOS)
                stiftGeaendert = false
                #endif
            } catch {
                meldung = "Speichern fehlgeschlagen: " + error.localizedDescription
                return
            }
        }
        if noteGeaendert { noteSpeichern(s) }
    }

    // MARK: Noten

    private func appSchueler(_ s: DriveSpace) -> (Klasse, Schueler)? {
        let kn = klasse.trimmingCharacters(in: .whitespaces).lowercased()
        guard let k = store.doc.klassen.aktiv.first(where: { $0.name.trimmingCharacters(in: .whitespaces).lowercased() == kn }) else { return nil }
        let n = s.schueler.lowercased().replacingOccurrences(of: ",", with: " ")
            .split(separator: " ").joined(separator: " ")
        let treffer = (k.schueler ?? []).first { x in
            let a = "\(x.vorname) \(x.nachname)".lowercased(), b = "\(x.nachname) \(x.vorname)".lowercased()
            return n == a || n == b
        }
        return treffer.map { (k, $0) }
    }

    private func noteLaden(_ s: DriveSpace) {
        note = 0
        noteGeaendert = false
        guard !notenFach.isEmpty, let nw = nachweis, let x = appSchueler(s)?.1 else { return }
        note = store.doc.noten.aktiv.first { $0.nachweis == nw.id && $0.schueler == x.id }?.note ?? 0
    }

    private func noteSpeichern(_ s: DriveSpace) {
        guard !notenFach.isEmpty else { return }
        guard let treffer = appSchueler(s) else {
            meldung = "Note nicht übernommen: \(s.schueler) ist in der Klasse \(klasse) der App nicht eingetragen."
            return
        }
        let (k, x) = treffer
        let nw = nachweis ?? Leistungsnachweis(klasse: k.id, fach: notenFach, art: notenArt, datum: Tag.start(Date()),
                                                thema: (name as NSString).deletingPathExtension)
        nachweis = nw
        store.speichere(nw, werte: [x.id: note])
        noteGeaendert = false
    }
}
