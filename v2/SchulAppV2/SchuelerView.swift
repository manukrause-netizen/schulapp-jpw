import SwiftUI

/// Angaben zu einer Schülerin oder einem Schüler. Liegt nur verschlüsselt in der eigenen Sync-Datei.
struct SchuelerBearbeiten: View {
    @Environment(\.dismiss) private var dismiss
    @State var s: Schueler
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
                                .foregroundStyle(.orange).fontWeight(.semibold)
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
    @AppStorage("v2.schuelerTeil") private var teil: Teil = .liste
    @State private var auswahl: Schueler?

    private var klasse: Klasse? {
        store.klassen.first { $0.id.uuidString == klasseText } ?? store.klassen.first
    }

    var body: some View {
        Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else if teil != .liste {
                ContentUnavailableView(teil.rawValue, systemImage: teil.symbol,
                                       description: Text("Die Klassenübersicht für diesen Bereich wird als Nächstes gebaut. Einträge zu einzelnen Schülern findest du schon jetzt unter „Schüler“ → Kachel antippen."))
            } else if let k = klasse {
                ScrollView {
                    if k.schuelerSortiert.isEmpty {
                        ContentUnavailableView("Noch keine Schüler", systemImage: "person.crop.circle.badge.plus",
                                               description: Text("Trage die Schülerinnen und Schüler unter Klassen → \(k.name) ein (einzeln, als Liste oder aus einer Datei)."))
                            .padding(.top, 40)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 10)], spacing: 10) {
                        ForEach(k.schuelerSortiert) { s in
                            Button { auswahl = s } label: { SchuelerKachel(s: s) }
                                .buttonStyle(.plain)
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
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Bereich", selection: $teil) {
                    ForEach(Teil.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            if store.klassen.count > 1 {
                ToolbarItem {
                    Picker("Klasse", selection: Binding(get: { klasse?.id.uuidString ?? "" }, set: { klasseText = $0 })) {
                        ForEach(store.klassen) { Text($0.name).tag($0.id.uuidString) }
                    }
                    .pickerStyle(.menu)
                }
            }
        }
    }
}

/// Kleine Kachel mit Initialen, Name und Hinweisen.
struct SchuelerKachel: View {
    let s: Schueler

    private var initialen: String {
        (s.vorname.prefix(1) + s.nachname.prefix(1)).uppercased()
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(initialen)
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.accentColor.opacity(0.85)))
            VStack(alignment: .leading, spacing: 2) {
                Text(s.vorname).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(s.nachname).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            if !s.kuerzel.isEmpty {
                Text(s.kuerzel.joined(separator: " · "))
                    .font(.caption2.weight(.semibold)).foregroundStyle(.orange).lineLimit(1)
                    .help(s.kurzinfo.joined(separator: " · "))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.background.secondary))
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
                            SchuelerKachel(s: s).frame(maxWidth: 260)
                            Spacer()
                        }
                        .listRowBackground(Color.clear)
                        if let g = s.geschlecht { LabeledContent("Geschlecht", value: g) }
                        if let d = s.geburtsdatum {
                            LabeledContent("Geburtsdatum", value: "\(d.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year())) (\(alter(d)) Jahre)")
                        }
                        LabeledContent("Klasse", value: store.klassenName(klasse))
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
                        Section("Medikamente") { Label(m, systemImage: "cross.case").foregroundStyle(.red) }
                    }
                    let besonders = besonderheiten(s)
                    if !besonders.isEmpty {
                        Section("Besonderheiten") {
                            ForEach(besonders, id: \.self) { Text($0) }
                            if s.notenaussetzung == true {
                                Label("Förderplan bzw. Zeugniskommentar nicht vergessen!", systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange).fontWeight(.semibold)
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
                    SchuelerBearbeiten(s: s) { neu in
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
