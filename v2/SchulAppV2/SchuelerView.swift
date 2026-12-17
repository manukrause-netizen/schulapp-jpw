import SwiftUI

/// Angaben zu einer Schülerin oder einem Schüler. Liegt nur verschlüsselt in der eigenen Sync-Datei.
struct SchuelerBearbeiten: View {
    @Environment(\.dismiss) private var dismiss
    @State var s: Schueler
    var klassenFaecher: [String] = []
    let fertig: (Schueler) -> Void

    private func text(_ k: WritableKeyPath<Schueler, String?>) -> Binding<String> {
        Binding(get: { s[keyPath: k] ?? "" },
                set: { s[keyPath: k] = $0.isEmpty ? nil : $0 })
    }
    private func an(_ k: WritableKeyPath<Schueler, Bool?>) -> Binding<Bool> {
        Binding(get: { s[keyPath: k] ?? false }, set: { s[keyPath: k] = $0 ? true : nil })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Vorname", text: $s.vorname)
                    TextField("Nachname", text: $s.nachname)
                    Picker("Geschlecht", selection: $s.geschlecht) {
                        Text("Keine Angabe").tag(String?.none)
                        ForEach(Schueler.geschlechter, id: \.self) { Text($0).tag(String?.some($0)) }
                    }
                    .pickerStyle(.menu)
                    Toggle("Geburtsdatum angeben", isOn: Binding(
                        get: { s.geburtsdatum != nil },
                        set: { s.geburtsdatum = $0 ? (s.geburtsdatum ?? Tag.plus(Date(), -12 * 365)) : nil }))
                    if s.geburtsdatum != nil {
                        DatePicker("Geburtsdatum", selection: Binding(get: { s.geburtsdatum ?? Date() }, set: { s.geburtsdatum = Tag.start($0) }),
                                   in: ...Date(), displayedComponents: .date)
                    }
                }
                FaecherWahlAbschnitt(s: $s, klassenFaecher: klassenFaecher)
                Section("Kontakt") {
                    telefon("Telefon 1", \.telefon1)
                    telefon("Telefon 2", \.telefon2)
                }
                Section("Adresse") {
                    HStack {
                        TextField("Straße", text: text(\.strasse))
                        TextField("Nr.", text: text(\.hausnummer)).frame(maxWidth: 70)
                    }
                    HStack {
                        TextField("PLZ", text: text(\.plz)).frame(maxWidth: 80)
                            #if os(iOS)
                            .keyboardType(.numberPad)
                            #endif
                        TextField("Ort", text: text(\.ort))
                    }
                }
                Section("Medikamente") {
                    TextField("z. B. Notfallmedikament, Allergie", text: text(\.medikamente), axis: .vertical)
                        .lineLimit(2...5).labelsHidden()
                }
                Section("Besonderheiten") {
                    Picker("LRS / RS / LS", selection: Binding(get: { s.teilleistung ?? .keine },
                                                              set: { s.teilleistung = $0 == .keine ? nil : $0
                                                                     if $0 == .keine { s.notenaussetzung = nil } })) {
                        ForEach(Schueler.Teilleistung.allCases, id: \.self) { Text($0.langname).tag($0) }
                    }
                    .pickerStyle(.menu)
                    if let tl = s.teilleistung, tl != .keine {
                        Toggle("Notenaussetzung", isOn: an(\.notenaussetzung))
                        if s.notenaussetzung == true {
                            Label("Förderplan bzw. Zeugniskommentar nicht vergessen!", systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(Palette.kupfer).fontWeight(.semibold)
                        }
                    }
                    Toggle("Dyskalkulie", isOn: an(\.dyskalkulie))
                    Toggle("Sonderpädagogischer Förderbedarf", isOn: an(\.foerderbedarf))
                    if s.foerderbedarf == true {
                        ForEach(Schueler.foerderBereiche, id: \.self) { b in
                            Toggle(b, isOn: Binding(
                                get: { s.foerderbereiche?.contains(b) ?? false },
                                set: { ein in
                                    var l = s.foerderbereiche ?? []
                                    if ein { l.append(b) } else { l.removeAll { $0 == b } }
                                    s.foerderbereiche = l.isEmpty ? nil : l
                                }))
                            .padding(.leading, 16)
                        }
                    }
                }
                Section("Sonstiges") {
                    TextField("Freie Notizen", text: text(\.sonstiges), axis: .vertical)
                        .lineLimit(3...8).labelsHidden()
                }
                Section {
                    Text("Diese Angaben liegen nur verschlüsselt in deiner Sync-Datei. Gesundheitsdaten und Förderbedarf sind besonders geschützte Daten: Trage nur ein, was du für den Unterricht wirklich brauchst.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(s.vorname.isEmpty && s.nachname.isEmpty ? "Schüler" : "\(s.vorname) \(s.nachname)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        s.vorname = s.vorname.trimmingCharacters(in: .whitespaces)
                        s.nachname = s.nachname.trimmingCharacters(in: .whitespaces)
                        fertig(s)
                        dismiss()
                    }
                    .disabled(s.vorname.trimmingCharacters(in: .whitespaces).isEmpty && s.nachname.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 520, minHeight: 640, idealHeight: 760)
        #endif
    }

    private func telefon(_ titel: String, _ k: WritableKeyPath<Schueler, String?>) -> some View {
        TextField(titel, text: text(k))
            #if os(iOS)
            .keyboardType(.phonePad)
            .textContentType(.telephoneNumber)
            #endif
    }
}

/// Modul Schüler: alle Schülerinnen und Schüler einer Klasse als kleine Kacheln.
struct SchuelerModulView: View {
    enum Teil: String, CaseIterable, Identifiable {
        case liste = "Schüler", beobachtungen = "Unterrichtsbeobachtungen", gespraeche = "Gesprächsnotizen", hausaufgaben = "Vergessene Hausaufgaben"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .liste: return "person.2"
            case .beobachtungen: return "eye"
            case .gespraeche: return "bubble.left.and.bubble.right"
            case .hausaufgaben: return "pencil.slash"
            }
        }
    }

    @EnvironmentObject private var store: SyncStore
    @AppStorage("v2.schuelerKlasse") private var klasseText = ""
    @Environment(\.imOrt) private var imOrt
    @AppStorage("v2.schuelerTeil") private var teil: Teil = .liste
    @State private var auswahl: Schueler?
    /// Gewählte Hausaufgabe für die Kontrolle: Kachel antippen = vorgezeigt.
    @State private var kontrolleID: UUID?

    private func kandidaten(_ k: Klasse) -> [Hausaufgabe] {
        let heute = Tag.start(Date())
        return store.doc.hausaufgaben.aktiv
            .filter { $0.klasse == k.id && $0.faellig >= Tag.plus(heute, -14) && $0.faellig <= Tag.plus(heute, 1) }
            .sorted { $0.faellig > $1.faellig }
    }

    private var kontrolle: Hausaufgabe? {
        guard let kontrolleID, let k = klasse else { return nil }
        return store.doc.hausaufgaben.aktiv.first { $0.id == kontrolleID && $0.klasse == k.id }
    }

    private var klasse: Klasse? {
        store.klassen.first { $0.id.uuidString == klasseText } ?? store.klassen.first
    }

    var body: some View {
        Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else if teil != .liste, let k = klasse {
                KlassenEintraegeListe(klasse: k, teil: teil)
            } else if let k = klasse {
                ScrollView {
                    if k.schuelerSortiert.isEmpty {
                        ContentUnavailableView("Noch keine Schüler", systemImage: "person.crop.circle.badge.plus",
                                               description: Text("Trage die Schülerinnen und Schüler unter Klassen → \(k.name) ein (einzeln, als Liste oder aus einer Datei)."))
                            .padding(.top, 40)
                    }
                    if let h = kontrolle, !k.schuelerSortiert.isEmpty {
                        KontrollLeiste(h: h, schueler: k.schuelerSortiert) { kontrolleID = nil }
                            .padding([.horizontal, .top])
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 210, maximum: 320), spacing: 12)], spacing: 12) {
                        ForEach(k.schuelerSortiert) { s in
                            SchuelerKachel(s: s, kontrollen: kontrolle.map { [$0] } ?? [])
                                .onTapGesture {
                                    if let h = kontrolle { store.vorgezeigtUmschalten(h.id, s.id) } else { auswahl = s }
                                }
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                    .padding()
                }
                .sheet(item: $auswahl) { s in
                    SchuelerUebersicht(klasse: k.id, schuelerID: s.id)
                }
            }
        }
        .navigationTitle(klasse.map { "Schüler \($0.name)" } ?? "Schüler")
        .onAppear { store.vergesseneNachtragen() }
        .bereichsWahl(titel: klasse.map { "Schüler \($0.name)" } ?? "Schüler") {
            Picker("Bereich", selection: $teil) {
                ForEach(Teil.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        .toolbar {
            if let k = klasse, teil == .liste {
                ToolbarItem {
                    Menu {
                        if kontrolleID != nil {
                            Button("Kontrolle beenden", systemImage: "xmark") { kontrolleID = nil }
                            Divider()
                        }
                        let liste = kandidaten(k)
                        if liste.isEmpty { Text("Keine Hausaufgaben in den letzten zwei Wochen") }
                        ForEach(liste) { h in
                            Button {
                                kontrolleID = h.id
                            } label: {
                                Text("\(h.fach) · fällig \(Tag.relativ(h.faellig)): \(h.text)")
                            }
                        }
                    } label: {
                        Label(kontrolle.map { "HA-Kontrolle: \($0.fach)" } ?? "HA-Kontrolle", systemImage: "checklist.checked")
                            .labelStyle(.titleAndIcon)
                    }
                    .help("Hausaufgabe wählen und dann die Kacheln der Schüler antippen, die sie vorgezeigt haben")
                }
            }
            if store.klassen.count > 1 && !imOrt {
                ToolbarItem {
                    Picker("Klasse", selection: Binding(get: { klasse?.id.uuidString ?? "" }, set: { klasseText = $0 })) {
                        ForEach(store.klassen) { Text($0.name).tag($0.id.uuidString) }
                    }
                    .dropDown(klasse?.name ?? "")
                }
            }
        }
    }
}

/// Leiste über den Kacheln während der Hausaufgaben-Kontrolle.
struct KontrollLeiste: View {
    @EnvironmentObject private var store: SyncStore
    let h: Hausaufgabe
    let schueler: [Schueler]
    let beenden: () -> Void

    var body: some View {
        let ja = schueler.filter { h.vorgezeigt?[$0.id.uuidString] == true }.count
        HStack(spacing: 12) {
            Image(systemName: "checklist.checked").font(.title2).foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(h.fach): \(h.text)").font(.headline).lineLimit(2)
                Text("Fällig \(Tag.relativ(h.faellig)) · \(ja) von \(schueler.count) vorgezeigt · Kachel antippen zum Abhaken")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Alle vorgezeigt") { store.alleVorgezeigt(h.id, schueler.map(\.id)) }
            Button { beenden() } label: { Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary) }
                .buttonStyle(.plain)
                .help("Kontrolle beenden ohne Einträge")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.accentColor.opacity(0.10)))
    }
}

extension SyncStore {
    /// Vorgezeigt an/aus. Wer nachträglich vorzeigt, bekommt die vergessene HA als nachgereicht markiert.
    func vorgezeigtUmschalten(_ ha: UUID, _ schueler: UUID) {
        let jetzt = doc.hausaufgaben.first { $0.id == ha }?.vorgezeigt?[schueler.uuidString] ?? false
        vorgezeigtSetzen([ha], schueler, !jetzt)
    }

    /// Großer Kreis: alle Hausaufgaben eines Schülers auf einmal (sind schon alle vorgezeigt, werden alle zurückgesetzt).
    func alleUmschalten(_ has: [UUID], _ schueler: UUID) {
        let alle = has.allSatisfy { id in doc.hausaufgaben.first { $0.id == id }?.vorgezeigt?[schueler.uuidString] == true }
        vorgezeigtSetzen(has, schueler, !alle)
    }

    func vorgezeigtSetzen(_ has: [UUID], _ schueler: UUID, _ neu: Bool) {
        let jetzt = Date()
        aendern { d in
          for ha in has {
            guard let i = d.hausaufgaben.firstIndex(where: { $0.id == ha }) else { continue }
            var v = d.hausaufgaben[i].vorgezeigt ?? [:]
            v[schueler.uuidString] = neu
            d.hausaufgaben[i].vorgezeigt = v
            d.hausaufgaben[i].geaendert = jetzt
            let h = d.hausaufgaben[i]
            for j in d.schuelerEintraege.indices where !d.schuelerEintraege[j].geloescht
                && d.schuelerEintraege[j].schueler == schueler && d.schuelerEintraege[j].art == .hausaufgabe
                && d.schuelerEintraege[j].fach == h.fach && Tag.gleich(d.schuelerEintraege[j].datum, h.faellig) {
                d.schuelerEintraege[j].nachgereicht = neu ? jetzt : nil
                d.schuelerEintraege[j].geaendert = jetzt
            }
          }
        }
    }

    func alleVorgezeigt(_ ha: UUID, _ schueler: [UUID]) {
        aendern { d in
            guard let i = d.hausaufgaben.firstIndex(where: { $0.id == ha }) else { return }
            var v = d.hausaufgaben[i].vorgezeigt ?? [:]
            for s in schueler { v[s.uuidString] = true }
            d.hausaufgaben[i].vorgezeigt = v
            d.hausaufgaben[i].geaendert = Date()
        }
    }

    /// Wer bis zum Ende des Fälligkeitstags nicht vorgezeigt hat, bekommt „Hausaufgabe vergessen“.
    /// Nur für Hausaufgaben, bei denen schon jemand abgehakt wurde (sonst wurde gar nicht kontrolliert).
    func vergesseneNachtragen() {
        let heute = Tag.start(Date())
        let offen = doc.hausaufgaben.aktiv.filter {
            Tag.start($0.faellig) < heute && $0.faellig >= Tag.plus(heute, -30) && $0.kontrolliert != true
                && ($0.vorgezeigt ?? [:]).values.contains(true)
        }
        for h in offen {
            guard let k = klasse(h.klasse) else { continue }
            haKontrolleAbschliessen(h.id, schueler: k.schuelerSortiert)
        }
    }

    /// Kontrolle abschließen: Wer nicht vorgezeigt hat, bekommt „Hausaufgabe vergessen“ (nicht doppelt).
    func haKontrolleAbschliessen(_ ha: UUID, schueler: [Schueler]) {
        let jetzt = Date()
        aendern { d in
            guard let i = d.hausaufgaben.firstIndex(where: { $0.id == ha }) else { return }
            var v = d.hausaufgaben[i].vorgezeigt ?? [:]
            for s in schueler where v[s.id.uuidString] == nil { v[s.id.uuidString] = false }
            d.hausaufgaben[i].vorgezeigt = v
            d.hausaufgaben[i].kontrolliert = true
            d.hausaufgaben[i].geaendert = jetzt
            let h = d.hausaufgaben[i]
            for s in schueler where v[s.id.uuidString] != true {
                let schon = d.schuelerEintraege.contains {
                    !$0.geloescht && $0.schueler == s.id && $0.art == .hausaufgabe && $0.fach == h.fach && Tag.gleich($0.datum, h.faellig)
                }
                if !schon {
                    var e = SchuelerEintrag(klasse: h.klasse, schueler: s.id, art: .hausaufgabe, datum: Tag.start(h.faellig), fach: h.fach, text: h.text)
                    e.geaendert = jetzt
                    d.schuelerEintraege.append(e)
                }
            }
        }
    }
}

/// Kleine Kachel mit Initialen, Name und Hinweisen.
struct SchuelerKachel: View {
    @EnvironmentObject private var store: SyncStore
    let s: Schueler
    /// Während der HA-Kontrolle: großer Kreis = alle vorgezeigt, kleine Kreise = einzelne Hausaufgaben.
    var kontrollen: [Hausaufgabe] = []
    /// Kleine Kreise mit Fälligkeitsdatum (Übersicht aller Hausaufgaben).
    var mitDatum = false

    private func an(_ h: Hausaufgabe) -> Bool { h.vorgezeigt?[s.id.uuidString] == true }
    private var alleAn: Bool { !kontrollen.isEmpty && kontrollen.allSatisfy(an) }

    private var initialen: String {
        (s.vorname.prefix(1) + s.nachname.prefix(1)).uppercased()
    }

    /// Vergessene, noch nicht nachgereichte Hausaufgaben der letzten Woche: Diese müssen nachgereicht werden.
    /// Ältere stehen nur noch unter „Vergessene Hausaufgaben“.
    private var nachreichen: [SchuelerEintrag] {
        let heute = Tag.start(Date())
        let ab = Tag.plus(heute, -7)
        return store.doc.schuelerEintraege.aktiv
            .filter { $0.schueler == s.id && $0.art == .hausaufgabe && $0.nachgereicht == nil && $0.datum >= ab && $0.datum <= heute }
            .sorted { $0.datum < $1.datum }
    }

    private var vergessenGesamt: Int {
        let ab = Schuljahr.beginn
        return store.doc.schuelerEintraege.aktiv
            .filter { $0.schueler == s.id && $0.art == .hausaufgabe && $0.nachgereicht == nil && $0.datum >= ab }.count
    }

    var body: some View {
        let offen = nachreichen
        let gesamt = vergessenGesamt
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Text(initialen)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Color.accentColor.opacity(0.85)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.vorname).font(.headline).lineLimit(1)
                    Text(s.nachname).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if !kontrollen.isEmpty {
                    let teil = !alleAn && kontrollen.contains(where: an)
                    Button { store.alleUmschalten(kontrollen.map(\.id), s.id) } label: {
                        Image(systemName: alleAn ? "checkmark.circle.fill" : teil ? "circle.lefthalf.filled" : "circle")
                            .font(.system(size: 30))
                            .foregroundStyle(alleAn || teil ? Palette.salbei : Color.secondary.opacity(0.5))
                    }
                    .buttonStyle(.borderless)
                    .help(kontrollen.count > 1 ? "Alle Hausaufgaben vorgezeigt" : "Vorgezeigt")
                }
            }
            if kontrollen.count > 1 {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(kontrollen) { h in
                        Button { store.vorgezeigtUmschalten(h.id, s.id) } label: {
                            HStack(spacing: 6) {
                                Image(systemName: an(h) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(an(h) ? Palette.salbei : Color.secondary.opacity(0.6))
                                Text((mitDatum ? h.faellig.formatted(.dateTime.day(.twoDigits).month(.twoDigits)) + " " : "") + "\(h.fach): \(h.text)")
                                    .font(.caption).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.primary)
                    }
                }
            }
            if !s.kuerzel.isEmpty {
                Text(s.kuerzel.joined(separator: " · "))
                    .font(.caption.weight(.semibold)).foregroundStyle(Palette.kupfer).lineLimit(1)
                    .help(s.kurzinfo.joined(separator: " · "))
            }
            if !offen.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(offen) { e in
                        HStack(spacing: 6) {
                            Label("HA nachreichen: " + (e.fach.isEmpty ? "" : e.fach + " ")
                                  + "(" + e.datum.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "de_DE"))) + ")",
                                  systemImage: "book.closed")
                                .font(.caption.weight(.semibold)).foregroundStyle(Palette.terrakotta).lineLimit(1)
                            Spacer(minLength: 0)
                            Button {
                                var n = e; n.nachgereicht = Date(); store.speichere(n, in: \.schuelerEintraege)
                            } label: {
                                Image(systemName: "checkmark.circle").font(.title3).foregroundStyle(Palette.salbei)
                            }
                            .buttonStyle(.borderless)
                            .help("Nachgereicht")
                            .accessibilityLabel("Nachgereicht")
                        }
                    }
                }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8).fill(Palette.terrakotta.opacity(0.08)))
            }
            Spacer(minLength: 0)
            if gesamt > 0 {
                Text("\(gesamt)× Hausaufgabe vergessen (Schuljahr)").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.background.secondary))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(alleAn ? Palette.salbei : (offen.isEmpty ? Color.clear : Palette.terrakotta.opacity(0.5)),
                    lineWidth: kontrollen.isEmpty ? 1.5 : 2.5))
        .contentShape(Rectangle())
    }
}

/// Übersicht einer Schülerin / eines Schülers (Stammdaten und Besonderheiten).
struct SchuelerUebersicht: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let klasse: UUID
    let schuelerID: UUID
    @State private var bearbeiten = false

    private var s: Schueler? { store.klasse(klasse)?.schueler?.first { $0.id == schuelerID } }

    var body: some View {
        NavigationStack {
            Form {
                if let s {
                    Section {
                        HStack(spacing: 14) {
                            SchuelerKachel(s: s).frame(maxWidth: 320)
                            Spacer()
                        }
                        .listRowBackground(Color.clear)
                        if let g = s.geschlecht { LabeledContent("Geschlecht", value: g) }
                        if let d = s.geburtsdatum {
                            LabeledContent("Geburtsdatum", value: "\(d.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year())) (\(alter(d)) Jahre)")
                        }
                        LabeledContent("Klasse", value: store.klassenName(klasse))
                    }
                    let wahl = Faecher.wahlgruppen.compactMap { g in s.wahl(g).map { (g.titel, $0) } }
                    Section("Fächer") {
                        if wahl.isEmpty {
                            Text("Religion, Wahlpflichtfach und Kunst/Musik sind noch nicht festgelegt.").foregroundStyle(.secondary)
                        }
                        ForEach(wahl, id: \.0) { LabeledContent($0.0, value: $0.1) }
                        Button("Fächer zuordnen …", systemImage: "books.vertical") { bearbeiten = true }
                    }
                    if s.telefon1 != nil || s.telefon2 != nil {
                        Section("Kontakt") {
                            if let t = s.telefon1 { telefon("Telefon 1", t) }
                            if let t = s.telefon2 { telefon("Telefon 2", t) }
                        }
                    }
                    let adresse = [[s.strasse, s.hausnummer].compactMap { $0 }.joined(separator: " "),
                                   [s.plz, s.ort].compactMap { $0 }.joined(separator: " ")].filter { !$0.isEmpty }
                    if !adresse.isEmpty {
                        Section("Adresse") { Text(adresse.joined(separator: "\n")) }
                    }
                    if let m = s.medikamente {
                        Section("Medikamente") { Label(m, systemImage: "cross.case").foregroundStyle(Palette.terrakotta) }
                    }
                    let besonders = besonderheiten(s)
                    if !besonders.isEmpty {
                        Section("Besonderheiten") {
                            ForEach(besonders, id: \.self) { Text($0) }
                            if s.notenaussetzung == true {
                                Label("Förderplan bzw. Zeugniskommentar nicht vergessen!", systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(Palette.kupfer).fontWeight(.semibold)
                            }
                        }
                    }
                    if let x = s.sonstiges {
                        Section("Sonstiges") { Text(x) }
                    }
                    EintraegeAbschnitt(titel: "Hausaufgaben vergessen", arten: [.hausaufgabe], klasse: klasse, schueler: schuelerID)
                    NotenAbschnitt(klasse: klasse, schueler: schuelerID)
                    EintraegeAbschnitt(titel: "Beobachtungen", arten: [.arbeitsverhalten, .sozialverhalten], klasse: klasse, schueler: schuelerID)
                    EintraegeAbschnitt(titel: "Notizen und Elterngespräche", arten: [.elterngespraech, .notiz], klasse: klasse, schueler: schuelerID)
                } else {
                    Text("Diese Person gibt es nicht mehr.").foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(s.map { "\($0.vorname) \($0.nachname)" } ?? "Schüler")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Bearbeiten") { bearbeiten = true }.disabled(s == nil) }
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .sheet(isPresented: $bearbeiten) {
                if let s {
                    SchuelerBearbeiten(s: s, klassenFaecher: store.klasse(klasse)?.faecher ?? []) { neu in
                        guard var k = store.klasse(klasse), let i = k.schueler?.firstIndex(where: { $0.id == neu.id }) else { return }
                        k.schueler?[i] = neu
                        store.speichere(k, in: \.klassen)
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 600, minHeight: 640, idealHeight: 800)
        #endif
    }

    private func alter(_ d: Date) -> Int {
        Tag.cal.dateComponents([.year], from: d, to: Date()).year ?? 0
    }

    @ViewBuilder private func telefon(_ titel: String, _ nummer: String) -> some View {
        let nur = nummer.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "tel:\(nur)") {
            LabeledContent(titel) { Link(nummer, destination: url) }
        } else {
            LabeledContent(titel, value: nummer)
        }
    }

    private func besonderheiten(_ s: Schueler) -> [String] {
        var t: [String] = []
        if let tl = s.teilleistung, tl != .keine {
            t.append(tl.langname + (s.notenaussetzung == true ? ", mit Notenaussetzung" : ", ohne Notenaussetzung"))
        }
        if s.dyskalkulie == true { t.append("Dyskalkulie") }
        if s.foerderbedarf == true {
            let b = s.foerderbereiche ?? []
            t.append("Sonderpädagogischer Förderbedarf" + (b.isEmpty ? "" : ": " + b.joined(separator: ", ")))
        }
        return t
    }
}


/// Klassenübersicht für Unterrichtsbeobachtungen, Gesprächsnotizen und vergessene Hausaufgaben.
private struct KlassenEintraegeListe: View {
    let klasse: Klasse
    let teil: SchuelerModulView.Teil
    @EnvironmentObject private var store: SyncStore

    private var arten: Set<SchuelerEintrag.Art> {
        switch teil {
        case .beobachtungen: return [.arbeitsverhalten, .sozialverhalten]
        case .gespraeche: return [.elterngespraech, .notiz]
        case .hausaufgaben: return [.hausaufgabe]
        case .liste: return []
        }
    }

    private var eintraege: [SchuelerEintrag] {
        store.doc.schuelerEintraege.aktiv
            .filter { $0.klasse == klasse.id && arten.contains($0.art) }
            .sorted { $0.datum > $1.datum }
    }

    private func name(_ id: UUID) -> String {
        klasse.schueler?.first { $0.id == id }?.name ?? "–"
    }

    var body: some View {
        let liste = eintraege
        if liste.isEmpty {
            Label("Keine Einträge", systemImage: teil.symbol)
                .font(.headline).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 40)
        } else {
            List(liste) { e in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: e.art.symbol).foregroundStyle(.secondary).frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(name(e.schueler)).font(.headline)
                            Spacer()
                            Text(e.datum.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "de_DE"))))
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        Text([teil == .hausaufgaben ? "" : e.art.rawValue, e.fach].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary)
                        if !e.text.isEmpty { Text(e.text).font(.body) }
                        if e.art == .hausaufgabe, let n = e.nachgereicht {
                            Text("nachgereicht am \(n.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE"))))")
                                .font(.caption).foregroundStyle(.green)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}
