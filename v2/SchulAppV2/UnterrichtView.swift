import SwiftUI

/// Modul Unterricht: fortlaufende Woche mit Datum auf Basis des festen Stundenplans (Modul Stundenplan).
/// Stunde antippen: Thema und Inhalt eintragen, Klasse/Fach nur für diesen Tag ändern,
/// Inhalt auf die nächste Stunde übertragen. Unter jedem Tag stehen die sonstigen Tätigkeiten.
struct UnterrichtView: View {
    @EnvironmentObject private var store: SyncStore
    /// Am Wochenende gleich die nächste Woche zeigen.
    @State private var montag = Tag.wochentag(Date()) > 5 ? Tag.plus(Tag.montag(Date()), 7) : Tag.montag(Date())
    @State private var blatt: Blatt?

    enum Blatt: Identifiable {
        case stunde(StundeAuswahl)
        case taetigkeit(Taetigkeit, neu: Bool)
        case nachweis
        case vorlage
        case klassenplan
        case farben
        case pause(PausenAuswahl)
        var id: String {
            switch self {
            case .stunde(let s): return "s" + s.id
            case .taetigkeit(let t, _): return "t" + t.id.uuidString
            case .nachweis: return "nachweis"
            case .vorlage: return "vorlage"
            case .klassenplan: return "klassenplan"
            case .farben: return "farben"
            case .pause(let p): return "p" + p.id
            }
        }
    }

    private var tage: [Date] { (0..<5).map { Tag.plus(montag, $0) } }

    var body: some View {
        Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 12) {
                        kopf
                        if store.doc.planStunden.aktiv.isEmpty {
                            Label {
                                Text("Lege zuerst deinen festen Stundenplan an. Er läuft dann jede Woche weiter.")
                            } icon: { Image(systemName: "info.circle") }
                            .foregroundStyle(.secondary)
                            Button("Stundenplan festlegen …") { blatt = .vorlage }.buttonStyle(.borderedProminent)
                        }
                        // iPad hochkant mit Seitenleiste: Woche seitlich verschiebbar statt aus dem Bild zu laufen.
                        // Woche passt sich der Fensterbreite an; erst unter 560 pt seitlich verschiebbar.
                        SeitlichVerschiebbar(minBreite: 560) { raster }
                        // Lehrnachweis unten rechts unter dem Wochenplan (Wunsch Manu).
                        HStack {
                            Spacer()
                            Button { blatt = .nachweis } label: {
                                Label("Lehrnachweis", systemImage: "doc.richtext")
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                        }
                        .padding(.top, 4)
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("Unterricht")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Stundenplan festlegen …", systemImage: "tablecells") { blatt = .vorlage }
                    Button("Klassenstundenplan …", systemImage: "person.3.sequence") { blatt = .klassenplan }
                    Button("Fächerfarben …", systemImage: "paintpalette") { blatt = .farben }
                    Button("Lehrnachweis …", systemImage: "doc.richtext") { blatt = .nachweis }
                } label: {
                    Label("Mehr", systemImage: "ellipsis.circle")
                }
            }
        }
        .sheet(item: $blatt) { b in
            switch b {
            case .stunde(let s): StundeBearbeiten(auswahl: s)
            case .taetigkeit(let t, let neu): TaetigkeitBearbeiten(t: t, istNeu: neu)
            case .nachweis: LehrnachweisView()
            case .vorlage: StundenplanVorlageView()
            case .klassenplan: KlassenStundenplanView()
            case .farben: FachFarbenView()
            case .pause(let p): AufsichtenBlatt(auswahl: p)
            }
        }
    }

    private var kopf: some View {
        HStack(spacing: 12) {
            Button { montag = Tag.plus(montag, -7) } label: { Image(systemName: "chevron.left") }
            Button { montag = Tag.plus(montag, 7) } label: { Image(systemName: "chevron.right") }
            Text("\(tage[0].formatted(.dateTime.day().month())) – \(tage[4].formatted(.dateTime.day().month().year()))")
                .font(.title3.bold()).lineLimit(1).minimumScaleFactor(0.7)
            Text("KW \(Tag.cal.component(.weekOfYear, from: montag))").foregroundStyle(.secondary)
            Spacer()
            Button("Heute") { montag = Tag.montag(Date()) }
                .disabled(Tag.gleich(montag, Tag.montag(Date())))
        }
        .buttonStyle(.bordered)
    }

    private var raster: some View {
        let idx = store.planungsIndex()
        let woche = tage.map { store.unterricht(am: $0, index: idx) }
        return Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                Text("").frame(width: 64)
                ForEach(0..<5, id: \.self) { i in tagKopf(tage[i]) }
            }
            ForEach(0..<Schuljahr.stunden.count, id: \.self) { st in
                GridRow {
                    VStack(spacing: 0) {
                        Text("\(st + 1).").font(.headline)
                        Text(Schuljahr.zeit(Schuljahr.stunden[st].beginn)).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(width: 64)
                    ForEach(0..<5, id: \.self) { i in
                        zelle(tage[i], st, woche[i].first { $0.stunde == st })
                    }
                }
                ForEach(Array(Schuljahr.pausen(nachStunde: st).enumerated()), id: \.offset) { _, pa in
                    GridRow {
                        PausenKopf(pause: pa)
                        ForEach(0..<5, id: \.self) { i in
                            let tag = tage[i]
                            PausenZelle(aufsichten: store.aufsichten(am: tag, pause: pa.beginn),
                                        aktiv: Schuljahr.istSchultag(tag)) {
                                blatt = .pause(PausenAuswahl(pause: pa, wochentag: Tag.wochentag(tag), datum: tag))
                            }
                        }
                    }
                }
            }
            GridRow {
                Text("Sonstige Tätigkeiten").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).minimumScaleFactor(0.7).frame(width: 64)
                ForEach(0..<5, id: \.self) { i in taetigkeitenZelle(tage[i]) }
            }
        }
    }

    private func tagKopf(_ d: Date) -> some View {
        let heute = Tag.gleich(d, Date())
        return VStack(spacing: 1) {
            Text(Tag.wochentage[Tag.wochentag(d) - 1]).font(.subheadline.weight(.semibold))
            Text(d.formatted(.dateTime.day().month(.twoDigits))).font(.caption)
            if let f = Schuljahr.ferien(am: d) {
                Text(f.name).font(.caption2).foregroundStyle(Palette.salbei).lineLimit(1)
            }
        }
        .foregroundStyle(heute ? Color.accentColor : .primary)
        .frame(minWidth: 90, maxWidth: .infinity)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 8).fill(heute ? Color.accentColor.opacity(0.12) : .clear))
    }

    @ViewBuilder private func zelle(_ tag: Date, _ st: Int, _ u: Unterricht?) -> some View {
        if !Schuljahr.istSchultag(tag) {
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.secondary.opacity(0.04))
                .frame(minWidth: 90, maxWidth: .infinity, minHeight: 64)
        } else {
            Button {
                blatt = .stunde(StundeAuswahl(datum: tag, stunde: st, unterricht: u))
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    if let u {
                        HStack(spacing: 4) {
                            Text("\(store.klassenNamen(u.alleKlassen)) · \(u.fachText)").font(.subheadline.weight(.semibold)).lineLimit(1)
                                .strikethrough(u.ausgefallen)
                            if u.abweichend {
                                Image(systemName: "arrow.triangle.swap").font(.caption2).foregroundStyle(Palette.kupfer)
                                    .help("Nur an diesem Tag geändert")
                            }
                            if store.doc.hausaufgaben.aktiv.contains(where: { u.alleKlassen.contains($0.klasse) && u.alleFaecher.contains($0.fach) && Tag.gleich($0.gestellt, tag) }) {
                                Image(systemName: "pencil.and.list.clipboard").font(.caption2).foregroundStyle(.secondary)
                                    .help("Hausaufgabe gestellt")
                            }
                        }
                        if u.ausgefallen {
                            Text("fällt aus").font(.caption).foregroundStyle(Palette.kupfer)
                        } else if !u.thema.isEmpty || !u.inhalt.isEmpty {
                            if !u.thema.isEmpty { Text(u.thema).font(.caption.weight(.medium)).lineLimit(2) }
                            if !u.inhalt.isEmpty {
                                Text(u.inhalt).font(.caption2).foregroundStyle(.secondary).lineLimit(3)
                            }
                        } else {
                            Text("Thema eintragen").font(.caption).foregroundStyle(.tertiary)
                        }
                    } else {
                        Image(systemName: "plus").foregroundStyle(.tertiary).frame(maxWidth: .infinity)
                    }
                }
                .frame(minWidth: 90, maxWidth: .infinity, minHeight: 64, alignment: u == nil ? .center : .topLeading)
                .padding(.horizontal, 8)
                .padding(.vertical, u == nil ? 0 : 6)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(u.map { FachFarbe.farbe($0.fach).opacity($0.ausgefallen ? 0.06 : 0.18) } ?? Color.secondary.opacity(0.06)))
                .overlay(alignment: .leading) {
                    if let u { RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(u.fach)).frame(width: 4).padding(.vertical, 6) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func taetigkeitenZelle(_ tag: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(store.taetigkeiten(am: tag)) { t in
                Button { blatt = .taetigkeit(t, neu: false) } label: {
                    HStack(alignment: .top, spacing: 4) {
                        Image(systemName: t.art.symbol).font(.caption2)
                        Text((t.stundenText.map { $0 + " · " } ?? "") + (t.text.isEmpty ? t.art.rawValue : t.text))
                            .font(.caption).lineLimit(3).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.1)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Button {
                blatt = .taetigkeit(Taetigkeit(datum: Tag.start(tag), art: .elterngespraech), neu: true)
            } label: {
                Label("Eintragen", systemImage: "plus").font(.caption).frame(maxWidth: .infinity, minHeight: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .frame(minWidth: 90, maxWidth: .infinity, minHeight: 40, alignment: .top)
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.secondary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4])))
    }
}

/// Angetippte Stunde (oder leeres Feld) in der Wochenansicht.
struct StundeAuswahl: Identifiable {
    let datum: Date
    let stunde: Int
    let unterricht: Unterricht?
    var id: String { "\(Tag.iso(datum))-\(stunde)" }
}

/// Eine Stunde an einem Tag: Thema, Inhalt, Ausfall, Klasse/Fach nur für diesen Tag, Übertragen.
struct StundeBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let auswahl: StundeAuswahl
    @State private var p: StundenPlanung
    @State private var klassen: [UUID]
    @State private var faecher: [String]
    @State private var fragen = false
    @State private var meldung: String?
    @State private var neueHA = ""
    @State private var haFaellig: Date
    /// Fach der neuen Hausaufgabe bei mehreren Fächern ("" = für alle Fächer der Stunde).
    @State private var haFach = ""

    init(auswahl: StundeAuswahl) {
        self.auswahl = auswahl
        let u = auswahl.unterricht
        var p = u?.planung ?? StundenPlanung(klasse: u?.klasse ?? UUID(), fach: u?.fach ?? "", datum: auswahl.datum, stunde: auswahl.stunde)
        if u == nil { p.abweichend = true }
        _p = State(initialValue: p)
        _klassen = State(initialValue: u?.alleKlassen ?? [])
        _faecher = State(initialValue: (u?.alleFaecher ?? []).filter { !$0.isEmpty })
        _haFaellig = State(initialValue: Schuljahr.naechsterSchultag(nach: auswahl.datum))
    }

    /// Alle Klassen und Fächer, die an diesem Tag tatsächlich gelten.
    private var effKlassen: [UUID] {
        abweichend ? klassen : (vorlage?.alleKlassen ?? auswahl.unterricht?.alleKlassen ?? [])
    }
    private var effFaecher: [String] {
        (abweichend ? faecher : (vorlage?.alleFaecher ?? auswahl.unterricht?.alleFaecher ?? [p.fach])).filter { !$0.isEmpty }
    }
    private var effKlasse: UUID? { effKlassen.first }
    private var effFach: String { effFaecher.first ?? "" }
    /// Fächer, für die eine neue Hausaufgabe gilt.
    private var haFaecher: [String] { haFach.isEmpty || !effFaecher.contains(haFach) ? effFaecher : [haFach] }

    /// Hausaufgaben, die in dieser Stunde gestellt wurden.
    private var hausaufgaben: [Hausaufgabe] {
        store.doc.hausaufgaben.aktiv.filter { effKlassen.contains($0.klasse) && effFaecher.contains($0.fach) && Tag.gleich($0.gestellt, auswahl.datum) }
    }

    /// Stunde laut festem Stundenplan an diesem Wochentag.
    private var vorlage: PlanStunde? {
        store.doc.planStunden.aktiv.first { $0.wochentag == Tag.wochentag(auswahl.datum) && $0.stunde == auswahl.stunde }
    }
    private var abweichend: Bool { p.abweichend == true }
    private var istLeer: Bool { p.inhaltsTeil.istLeer && !p.ausgefallen && !abweichend }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if abweichend {
                        KlassenAuswahl(klassen: $klassen)
                        FaecherAuswahl(faecher: $faecher)
                        if let v = vorlage {
                            Button("Wieder wie im Stundenplan (\(store.klassenNamen(v.alleKlassen)) · \(Faecher.text(v.alleFaecher)))") {
                                p.abweichend = false
                                p.weitereKlassen = nil
                                p.weitereFaecher = nil
                                klassen = v.alleKlassen
                                faecher = v.alleFaecher
                                p.fach = v.fach
                            }
                        }
                    } else if let u = auswahl.unterricht {
                        LabeledContent("Klasse und Fach", value: "\(store.klassenNamen(u.alleKlassen)) · \(u.fachText)")
                        Button("Nur an diesem Tag ändern …") {
                            p.abweichend = true
                            klassen = u.alleKlassen
                            faecher = u.alleFaecher.filter { !$0.isEmpty }
                        }
                    }
                } footer: {
                    if abweichend {
                        Text(vorlage == nil ? "Zusatzstunde nur an diesem Tag. Der feste Stundenplan bleibt unverändert."
                                            : "Gilt nur an diesem Tag. Der feste Stundenplan bleibt unverändert.")
                    }
                }
                Section("Thema") {
                    TextField("Thema der Stunde", text: $p.thema).labelsHidden()
                }
                Section("Inhalt") {
                    TextField("Inhalt, Ablauf, Material …", text: Binding(get: { p.inhalt ?? "" }, set: { p.inhalt = $0 }), axis: .vertical)
                        .lineLimit(4...12)
                        .labelsHidden()
                }
                Section("Hausaufgabe") {
                    ForEach(hausaufgaben) { h in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(h.text)
                                Text("\(store.klassenName(h.klasse))\(effFaecher.count > 1 ? " · " + h.fach : "") · bis \(Tag.relativ(h.faellig))").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) { store.loesche(h, in: \.hausaufgaben) } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Hausaufgabe löschen")
                        }
                    }
                    if effKlasse == nil || effFach.isEmpty {
                        Text("Wähle oben zuerst Klasse und Fach, dann kannst du eine Hausaufgabe eintragen.")
                            .font(.callout).foregroundStyle(.secondary)
                    } else {
                        TextField("Neue Hausaufgabe", text: $neueHA, prompt: Text("z. B. Buch S. 42 Nr. 3"), axis: .vertical)
                            .lineLimit(2...5)
                        if effFaecher.count > 1 {
                            Picker("Für Fach", selection: $haFach) {
                                Text("Alle Fächer der Stunde").tag("")
                                ForEach(effFaecher, id: \.self) { Text($0).tag($0) }
                            }
                            .pickerStyle(.menu)
                        }
                        DatePicker("Fällig am", selection: $haFaellig, in: auswahl.datum..., displayedComponents: .date)
                    }
                }
                Section {
                    Toggle("Stunde fällt aus", isOn: $p.ausgefallen)
                    Button {
                        fragen = true
                    } label: {
                        Label("Auf nächste Stunde übertragen", systemImage: "arrow.turn.down.right")
                    }
                    .disabled(p.inhaltsTeil.istLeer || effFach.isEmpty || effKlasse == nil)
                } footer: {
                    Text("Thema und Inhalt wandern in die nächste \(effFach.isEmpty ? "" : Faecher.text(effFaecher) + "-")Stunde dieser Klasse. Alle danach geplanten Stunden rutschen automatisch eine Stunde nach hinten.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("\(Tag.wochentage[Tag.wochentag(auswahl.datum) - 1]), \(auswahl.datum.formatted(.dateTime.day().month(.twoDigits))), \(auswahl.stunde + 1). Stunde")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { sichern(); dismiss() }
                        .disabled(abweichend && (klassen.isEmpty || faecher.isEmpty))
                }
            }
            .confirmationDialog("Auf nächste Stunde übertragen?", isPresented: $fragen, titleVisibility: .visible) {
                Button("Übertragen") { uebertragen() }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Diese Stunde wird leer, alle folgenden \(Faecher.text(effFaecher))-Stunden rutschen eins nach hinten.")
            }
            .onAppear { faelligVorschlagen() }
            .onChange(of: effFach) { _, _ in faelligVorschlagen() }
            .onChange(of: haFach) { _, _ in faelligVorschlagen() }
            .alert("Übertragen", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil; dismiss() } })) {
                Button("OK") {}
            } message: {
                Text(meldung ?? "")
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 540, minHeight: 560, idealHeight: 620)
        #endif
    }

    private func faelligVorschlagen() {
        guard let k = effKlasse, let f = haFaecher.first,
              let n = store.naechsteStunde(klasse: k, fach: f, nach: auswahl.datum) else { return }
        haFaellig = n
    }

    private func sichern() {
        let text = neueHA.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty, !effFach.isEmpty {
            for k in effKlassen {
                for f in haFaecher {
                    store.speichere(Hausaufgabe(klasse: k, fach: f, text: text, gestellt: Tag.start(auswahl.datum),
                                                faellig: Tag.start(haFaellig)), in: \.hausaufgaben)
                }
            }
            neueHA = ""
        }
        if abweichend {
            if let k = klassen.first { p.klasse = k }
            p.weitereKlassen = klassen.count > 1 ? Array(klassen.dropFirst()) : nil
            if let f = faecher.first { p.fach = f }
            p.weitereFaecher = faecher.count > 1 ? Array(faecher.dropFirst()) : nil
        } else if let v = vorlage {
            p.klasse = v.klasse
            p.fach = v.fach
            p.weitereKlassen = nil
            p.weitereFaecher = nil
        }
        // Leere Stunden ohne Eintrag nicht anlegen; einen vorhandenen leeren Eintrag entfernen.
        if istLeer {
            if auswahl.unterricht?.planung != nil { store.loesche(p, in: \.planungen) }
            return
        }
        store.speichere(p, in: \.planungen)
    }

    private func uebertragen() {
        sichern()
        guard let u = store.unterricht(am: auswahl.datum).first(where: { $0.stunde == auswahl.stunde }) else { return }
        let n = store.verschiebeNachHinten(ab: u)
        meldung = n > 1 ? "\(n) Stunden sind eine \(u.fachText)-Stunde nach hinten gerutscht."
                        : "Der Inhalt steht jetzt in der nächsten \(u.fachText)-Stunde."
    }
}

/// Sonstige Tätigkeit: Elterngespräch, Vertretung oder andere Aufgabe an einem Tag.
struct TaetigkeitBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var t: Taetigkeit
    let istNeu: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Art", selection: $t.art) {
                        ForEach(Taetigkeit.Art.allCases, id: \.self) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                    }
                    .pickerStyle(.menu)
                    Picker(t.art == .vertretung ? "Von" : "Stunde", selection: $t.stunde) {
                        Text("Ohne").tag(Int?.none)
                        ForEach(0..<Schuljahr.stunden.count, id: \.self) { Text("\($0 + 1). Stunde").tag(Int?.some($0)) }
                    }
                    .pickerStyle(.menu)
                    if t.art == .vertretung, let von = t.stunde {
                        Picker("Bis", selection: Binding(get: { max(t.bisStunde ?? von, von) }, set: { t.bisStunde = $0 })) {
                            ForEach(von..<Schuljahr.stunden.count, id: \.self) { Text("\($0 + 1). Stunde").tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                    DatePicker("Tag", selection: $t.datum, displayedComponents: .date)
                }
                Section("Beschreibung") {
                    TextField(platzhalter, text: $t.text, axis: .vertical)
                        .lineLimit(3...8)
                        .labelsHidden()
                }
                if !istNeu {
                    Section {
                        Button("Eintrag löschen", role: .destructive) {
                            store.loesche(t, in: \.taetigkeiten)
                            dismiss()
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Sonstige Tätigkeit" : t.art.rawValue)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        t.datum = Tag.start(t.datum)
                        if t.art != .vertretung || t.stunde == nil || (t.bisStunde ?? 0) <= (t.stunde ?? 0) { t.bisStunde = nil }
                        store.speichere(t, in: \.taetigkeiten)
                        dismiss()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 380)
        #endif
    }

    private var platzhalter: String {
        switch t.art {
        case .elterngespraech: return "z. B. Gespräch mit Eltern (7a), Thema"
        case .vertretung: return "z. B. Vertretung 6b, Mathematik"
        case .sonstiges: return "z. B. Konferenz, Fortbildung"
        }
    }
}
