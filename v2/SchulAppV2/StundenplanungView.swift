import SwiftUI

/// Stundenplanung mit Lehrnachweis: Stoffverteilung je Klasse und Fach (Lernbereiche mit Haken)
/// und Planung der einzelnen Stunden. Aus beidem entsteht der Lehrnachweis als PDF.
struct StundenplanungView: View {
    enum Teil: String, CaseIterable, Identifiable { case stunden = "Stunden", stoff = "Stoffverteilung", nachweis = "Lehrnachweis"; var id: String { rawValue } }

    @EnvironmentObject private var store: SyncStore
    @AppStorage("v2.planungKlasse") private var klasseID = ""
    @AppStorage("v2.planungFach") private var fach = ""
    @State private var teil: Teil = .stunden

    private var klasse: Binding<UUID?> {
        Binding(get: { UUID(uuidString: klasseID) }, set: { klasseID = $0?.uuidString ?? "" })
    }

    struct Kombi: Identifiable { let klasse: UUID; let fach: String; var id: String { klasse.uuidString + fach } }

    /// Klasse/Fach-Kombinationen aus dem Stundenplan, damit man schnell wechseln kann.
    private var kombis: [Kombi] {
        var seen = Set<String>(), out: [Kombi] = []
        for s in store.doc.planStunden.aktiv.sorted(by: { store.klassenName($0.klasse) < store.klassenName($1.klasse) }) {
            let k = Kombi(klasse: s.klasse, fach: s.fach)
            if store.klasse(s.klasse) != nil, seen.insert(k.id).inserted { out.append(k) }
        }
        return out
    }

    var body: some View {
        Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        if !kombis.isEmpty {
                            Menu {
                                ForEach(kombis) { k in
                                    Button("\(store.klassenName(k.klasse)) · \(k.fach)") { klasseID = k.klasse.uuidString; fach = k.fach }
                                }
                            } label: {
                                Label(klasse.wrappedValue.map { "\(store.klassenName($0)) · \(fach.isEmpty ? "Fach wählen" : fach)" } ?? "Klasse und Fach wählen",
                                      systemImage: "person.3")
                            }
                            .fixedSize()
                        } else {
                            KlassePicker(klasse: klasse).fixedSize()
                            FachPicker(klasse: klasse.wrappedValue, fach: $fach).fixedSize()
                        }
                        Spacer()
                        Picker("Teil", selection: $teil) {
                            ForEach(Teil.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(maxWidth: 380)
                    }
                    .padding(.horizontal).padding(.vertical, 10)
                    Divider()
                    if let k = klasse.wrappedValue, !fach.isEmpty {
                        switch teil {
                        case .stunden: StundenListe(klasse: k, fach: fach)
                        case .stoff: StoffverteilungView(klasse: k, fach: fach)
                        case .nachweis: LehrnachweisView(klasse: k, fach: fach)
                        }
                    } else {
                        ContentUnavailableView("Klasse und Fach wählen", systemImage: "book.pages",
                                               description: Text("Oben links wählst du, welche Klasse und welches Fach du planst."))
                    }
                }
            }
        }
        .navigationTitle("Stundenplanung")
        .onAppear {
            if UUID(uuidString: klasseID).flatMap(store.klasse) == nil, let k = kombis.first {
                klasseID = k.klasse.uuidString; fach = k.fach
            }
        }
    }
}

// MARK: - Stunden

struct StundenListe: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.openURL) private var openURL
    let klasse: UUID
    let fach: String
    @State private var bearbeiten: StundenPlanung?
    @State private var wochen = 4

    struct Termin: Identifiable { let datum: Date; let stunde: Int; var id: String { Tag.iso(datum) + "-\(stunde)" } }

    /// Stunden laut Stundenplan: 2 Wochen zurück bis `wochen` Wochen voraus, plus alle bereits geplanten.
    private var termine: [Termin] {
        let heute = Tag.start(Date())
        let slots = store.doc.planStunden.aktiv.filter { $0.klasse == klasse && $0.fach == fach }
        var out: [Termin] = []
        var d = Tag.plus(heute, -14)
        while d <= Tag.plus(heute, 7 * wochen) {
            if Schuljahr.istSchultag(d) {
                for s in slots where s.wochentag == Tag.wochentag(d) { out.append(Termin(datum: d, stunde: s.stunde)) }
            }
            d = Tag.plus(d, 1)
        }
        for p in planungen where !out.contains(where: { Tag.gleich($0.datum, p.datum) && $0.stunde == p.stunde }) {
            out.append(Termin(datum: p.datum, stunde: p.stunde))
        }
        return out.sorted { ($0.datum, $0.stunde) < ($1.datum, $1.stunde) }
    }

    private var planungen: [StundenPlanung] {
        store.doc.planungen.aktiv.filter { $0.klasse == klasse && $0.fach == fach }
    }

    private func planung(_ t: Termin) -> StundenPlanung? {
        planungen.first { Tag.gleich($0.datum, t.datum) && $0.stunde == t.stunde }
    }

    var body: some View {
        List {
            if termine.isEmpty {
                ContentUnavailableView("Keine Stunden", systemImage: "tablecells",
                                       description: Text("Trage im Stundenplan ein, wann du diese Klasse in diesem Fach hast."))
            }
            ForEach(termine) { t in
                let p = planung(t)
                let lb = p?.lernbereich.flatMap { id in store.doc.lernbereiche.first { $0.id == id } }
                Button {
                    bearbeiten = p ?? StundenPlanung(klasse: klasse, fach: fach, datum: t.datum, stunde: t.stunde,
                                                     lernbereich: aktuellerLernbereich?.id)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(Tag.relativ(t.datum)).font(.subheadline.weight(.semibold))
                            Text("\(t.stunde + 1). Std.").font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(width: 96, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            if let p, !p.thema.isEmpty { Text(p.thema) } else { Text("noch nicht geplant").foregroundStyle(.tertiary) }
                            if let lb { Text("LB \(lb.nr): \(lb.titel)").font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                        }
                        Spacer()
                        if p?.ausgefallen == true { Text("Ausfall").font(.caption).foregroundStyle(.orange) }
                        else if p?.gehalten == true { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).help("gehalten") }
                    }
                    .opacity(t.datum < Tag.start(Date()) && p?.gehalten != true ? 0.6 : 1)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Section {
                Button("Weitere 4 Wochen anzeigen") { wochen += 4 }
            }
        }
        .toolbar {
            ToolbarItem {
                Button { openURL(URL(string: "https://login.schulmanager-online.de/#/modules/classbook/enter/my/overview")!) } label: {
                    Label("Klassenbuch im Schulmanager", systemImage: "book.closed")
                }
                .help("Klassenbuch im Schulmanager öffnen")
            }
        }
        .sheet(item: $bearbeiten) { p in PlanungBearbeiten(planung: p) }
    }

    /// Erster noch nicht erledigter Lernbereich: Vorschlag für neue Stunden.
    private var aktuellerLernbereich: Lernbereich? {
        store.doc.lernbereiche.aktiv.filter { $0.klasse == klasse && $0.fach == fach && $0.erledigtAm == nil }.min { $0.nr < $1.nr }
    }
}

struct PlanungBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var planung: StundenPlanung

    private var lernbereiche: [Lernbereich] {
        store.doc.lernbereiche.aktiv.filter { $0.klasse == planung.klasse && $0.fach == planung.fach }.sorted { $0.nr < $1.nr }
    }
    private var summeMinuten: Int { planung.verlauf.reduce(0) { $0 + $1.minuten } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Thema der Stunde", text: $planung.thema)
                    TextField("Ziel: Die Schülerinnen und Schüler …", text: $planung.ziel, axis: .vertical).lineLimit(2...4)
                    Picker("Lernbereich", selection: $planung.lernbereich) {
                        Text("ohne").tag(UUID?.none)
                        ForEach(lernbereiche) { Text("LB \($0.nr): \($0.titel)").tag(UUID?.some($0.id)) }
                    }
                    .pickerStyle(.menu)
                }
                Section {
                    ForEach($planung.verlauf) { $ph in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                TextField("Phase", text: $ph.name).font(.headline)
                                Stepper("\(ph.minuten) min", value: $ph.minuten, in: 0...90, step: 5).fixedSize()
                            }
                            TextField("Was passiert? (Methode, Sozialform, Medien)", text: $ph.text, axis: .vertical).lineLimit(1...4)
                        }
                    }
                    .onDelete { planung.verlauf.remove(atOffsets: $0) }
                    .onMove { planung.verlauf.move(fromOffsets: $0, toOffset: $1) }
                    Menu {
                        ForEach(["Einstieg", "Erarbeitung", "Sicherung", "Übung", "Vertiefung", "Abschluss"], id: \.self) { n in
                            Button(n) { planung.verlauf.append(.init(name: n, minuten: n == "Erarbeitung" ? 15 : 5, text: "")) }
                        }
                    } label: { Label("Phase hinzufügen", systemImage: "plus") }
                } header: {
                    Text("Verlauf")
                } footer: {
                    if !planung.verlauf.isEmpty {
                        Text("Zusammen \(summeMinuten) von 45 Minuten").foregroundStyle(summeMinuten > 45 ? .orange : .secondary)
                    }
                }
                Section {
                    TextField("Material und Medien", text: $planung.material, axis: .vertical).lineLimit(1...4)
                    TextField("Notiz (z. B. was nicht geschafft wurde)", text: $planung.notiz, axis: .vertical).lineLimit(1...4)
                }
                Section {
                    Toggle("Stunde gehalten", isOn: $planung.gehalten)
                    Toggle("Stunde ausgefallen", isOn: $planung.ausgefallen)
                } footer: {
                    Text("Gehaltene Stunden erscheinen im Lehrnachweis. Was in der Stunde dran war, trägst du wie gewohnt auch im Schulmanager-Klassenbuch ein.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("\(store.klassenName(planung.klasse)) · \(planung.fach) · \(Tag.relativ(planung.datum)), \(planung.stunde + 1). Std.")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        if planung.ausgefallen { planung.gehalten = false }
                        store.speichere(planung, in: \.planungen)
                        dismiss()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 680)
        #endif
        .presentationDetents([.large])
    }
}

// MARK: - Stoffverteilung

struct StoffverteilungView: View {
    @EnvironmentObject private var store: SyncStore
    let klasse: UUID
    let fach: String
    @State private var bearbeiten: Lernbereich?

    private var bereiche: [Lernbereich] {
        store.doc.lernbereiche.aktiv.filter { $0.klasse == klasse && $0.fach == fach }.sorted { $0.nr < $1.nr }
    }

    private func gehalten(_ lb: Lernbereich) -> Int {
        store.doc.planungen.aktiv.filter { $0.lernbereich == lb.id && $0.gehalten }.count
    }

    var body: some View {
        List {
            if bereiche.isEmpty {
                ContentUnavailableView("Noch keine Lernbereiche", systemImage: "list.number",
                                       description: Text("Trage die Lernbereiche aus dem LehrplanPLUS für diese Klasse und dieses Fach ein, mit geplanten Kalenderwochen und Stunden."))
            }
            ForEach(bereiche) { lb in
                HStack(spacing: 12) {
                    Button {
                        var n = lb; n.erledigtAm = lb.erledigtAm == nil ? Tag.start(Date()) : nil
                        store.speichere(n, in: \.lernbereiche)
                    } label: {
                        Image(systemName: lb.erledigtAm != nil ? "checkmark.circle.fill" : "circle")
                            .font(.title2).foregroundStyle(lb.erledigtAm != nil ? Color.green : .secondary)
                    }
                    .buttonStyle(.plain)
                    Button { bearbeiten = lb } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("LB \(lb.nr): \(lb.titel)").font(.headline)
                            Text(details(lb)).font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .swipeActions {
                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(lb, in: \.lernbereiche) }
                }
                .contextMenu {
                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(lb, in: \.lernbereiche) }
                }
            }
        }
        .toolbar {
            ToolbarItem {
                Button {
                    bearbeiten = Lernbereich(klasse: klasse, fach: fach, nr: (bereiche.map(\.nr).max() ?? 0) + 1, titel: "")
                } label: { Label("Lernbereich hinzufügen", systemImage: "plus") }
            }
        }
        .sheet(item: $bearbeiten) { lb in LernbereichBearbeiten(lb: lb) }
    }

    private func details(_ lb: Lernbereich) -> String {
        var t: [String] = []
        if let v = lb.vonKW { t.append(lb.bisKW.map { $0 == v ? "KW \(v)" : "KW \(v)–\($0)" } ?? "ab KW \(v)") }
        let g = gehalten(lb)
        if let s = lb.stunden { t.append("\(g) von \(s) Stunden gehalten") } else if g > 0 { t.append("\(g) Stunden gehalten") }
        if let e = lb.erledigtAm { t.append("erledigt \(e.formatted(.dateTime.day().month(.twoDigits).year()))") }
        return t.isEmpty ? "noch nicht geplant" : t.joined(separator: " · ")
    }
}

struct LernbereichBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var lb: Lernbereich

    private func kwBinding(_ k: WritableKeyPath<Lernbereich, Int?>) -> Binding<Int> {
        Binding(get: { lb[keyPath: k] ?? 0 }, set: { lb[keyPath: k] = $0 == 0 ? nil : $0 })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Nummer: \(lb.nr)", value: $lb.nr, in: 1...30)
                    TextField("Titel laut LehrplanPLUS", text: $lb.titel, axis: .vertical).lineLimit(1...3)
                }
                Section("Planung") {
                    Stepper("Stunden: \(lb.stunden.map(String.init) ?? "–")", value: Binding(get: { lb.stunden ?? 0 }, set: { lb.stunden = $0 == 0 ? nil : $0 }), in: 0...80)
                    Stepper("von KW \(lb.vonKW.map(String.init) ?? "–")", value: kwBinding(\.vonKW), in: 0...53)
                    Stepper("bis KW \(lb.bisKW.map(String.init) ?? "–")", value: kwBinding(\.bisKW), in: 0...53)
                }
                Section {
                    TextField("Notiz (Schwerpunkte, Kompetenzerwartungen)", text: $lb.notiz, axis: .vertical).lineLimit(2...6)
                    Toggle("Erledigt", isOn: Binding(get: { lb.erledigtAm != nil }, set: { lb.erledigtAm = $0 ? (lb.erledigtAm ?? Tag.start(Date())) : nil }))
                }
            }
            .formStyle(.grouped)
            .navigationTitle(lb.titel.isEmpty ? "Neuer Lernbereich" : "LB \(lb.nr)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { store.speichere(lb, in: \.lernbereiche); dismiss() }
                        .disabled(lb.titel.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 480)
        #endif
    }
}
