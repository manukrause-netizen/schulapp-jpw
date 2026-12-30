import SwiftUI
import QuickLook

// MARK: - Modell

/// Belehrungsthema. Die Standardliste folgt dem Belehrungsplan der JPW; eigene kommen dazu.
/// Ein gespeicherter Eintrag mit der ID eines Standardthemas überschreibt es (bearbeitet oder ausgeblendet).
struct Belehrung: SyncRecord {
    /// Ausgeblendete Standard-Belehrungen lassen sich zurückholen: Inhalt behalten (keine Schülerdaten).
    static var loeschvermerkLeeren: Bool { false }
    var id = UUID()
    var titel: String
    var hinweis: String = ""
    var eigene: Bool = true
    /// Zeitraum im Schuljahr (Rohwert von Zeitraum), nil = ganzjährig.
    var zeitraum: String? = nil
    /// Kategorie (Rohwert von Kategorie).
    var kategorie: String? = nil
    var geaendert = Date()
    var geloescht = false

    var zr: Zeitraum { zeitraum.flatMap(Zeitraum.init(rawValue:)) ?? .ganzjaehrig }
    var kat: Kategorie { kategorie.flatMap(Kategorie.init(rawValue:)) ?? .sonstiges }

    enum Zeitraum: String, CaseIterable, Identifiable {
        case beginn = "Schuljahresbeginn", herbst = "Herbst", winter = "Winter", fruehjahr = "Frühjahr",
             sommer = "Vor dem Sommer", ganzjaehrig = "Ganzjährig"
        var id: String { rawValue }
        var monate: Set<Int> {
            switch self {
            case .beginn: return [9]
            case .herbst: return [10, 11]
            case .winter: return [12, 1, 2]
            case .fruehjahr: return [3, 4]
            case .sommer: return [5, 6, 7]
            case .ganzjaehrig: return Set(1...12)
            }
        }
        var zeit: String {
            switch self {
            case .beginn: return "September"
            case .herbst: return "Oktober – November"
            case .winter: return "Dezember – Februar"
            case .fruehjahr: return "März – April"
            case .sommer: return "Mai – Juli"
            case .ganzjaehrig: return "jederzeit"
            }
        }
        var symbol: String {
            switch self {
            case .beginn: return "backpack"
            case .herbst: return "leaf"
            case .winter: return "snowflake"
            case .fruehjahr: return "camera.macro"
            case .sommer: return "sun.max"
            case .ganzjaehrig: return "calendar"
            }
        }
        var jetzt: Bool { monate.contains(Tag.cal.component(.month, from: Date())) }
    }

    enum Kategorie: String, CaseIterable, Identifiable {
        case brandschutz = "Brandschutz", unfall = "Unfallverhütung", verkehr = "Verkehr",
             natur = "Natur und Tiere", gesundheit = "Gesundheit und Jugendschutz", sicherheit = "Persönliche Sicherheit",
             sonstiges = "Sonstiges"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .brandschutz: return "flame"
            case .unfall: return "cross.case"
            case .verkehr: return "bus"
            case .natur: return "pawprint"
            case .gesundheit: return "heart"
            case .sicherheit: return "person.badge.shield.checkmark"
            case .sonstiges: return "list.bullet"
            }
        }
        var farbe: Color {
            switch self {
            case .brandschutz: return Palette.terrakotta
            case .unfall: return Palette.kupfer
            case .verkehr: return Palette.graublau
            case .natur: return Palette.salbei
            case .gesundheit: return Palette.altrosa
            case .sicherheit: return Palette.flieder
            case .sonstiges: return .gray
            }
        }
    }

    private static func sid(_ n: Int) -> UUID { UUID(uuidString: String(format: "B0000000-0000-4000-8000-%012d", n))! }

    /// Belehrungsplan der JPW. Zeitraum und Kategorie sind Vorschläge und lassen sich je Belehrung ändern.
    static let standard: [Belehrung] = {
        typealias Z = Zeitraum
        typealias K = Kategorie
        let liste: [(String, String, Z, K)] = [
            ("Feueralarm", "Erster Feueralarm innerhalb der ersten 3 Wochen des Schuljahres. Lehrkräfte werden vorher durch die Schulleitung verständigt; Nachprüfung der Feuerlöscher durch die Schulleitung, Richtlinien für das Verhalten in Schulen bei Bränden und sonstigen Gefahren.", .beginn, .brandschutz),
            ("Gefährlichkeit der Tollwut", "", .fruehjahr, .natur),
            ("Unfallgefahren beim Baden", "", .sommer, .unfall),
            ("Verhinderung und Bekämpfung von Bränden", "", .winter, .brandschutz),
            ("Allgemeine Brandgefahren und Brandgefährdung der Wälder", "", .sommer, .brandschutz),
            ("Schulunfälle, Unfallverhütung, Sicherheitserziehung und Schülerunfallversicherung", "", .beginn, .unfall),
            ("Sicherheit im naturwissenschaftlichen Unterricht", "Verhalten bei Experimenten", .beginn, .unfall),
            ("Tierschutz", "", .fruehjahr, .natur),
            ("Gefahren beim Drachensteigen", "", .herbst, .unfall),
            ("Verhalten im Straßenverkehr und Benutzung der öffentlichen Verkehrsmittel", "", .beginn, .verkehr),
            ("Verhalten bei der Schülerbeförderung und an Schulbushaltestellen", "", .beginn, .verkehr),
            ("Gefahren beim Betreten zugefrorener Gewässer", "", .winter, .unfall),
            ("Gefahren beim Einlassen mit fremden Personen", "", .beginn, .sicherheit),
            ("Unfälle durch Sprengstoff", "Umgang mit Räum- und Fundmunition, Umgang mit Zündmitteln und pyrotechnischen Gegenständen", .winter, .sicherheit),
            ("Jugendschutzgesetz", "Jugendschutz in Gaststätten, Verbot der Anwesenheit von Kindern und Jugendlichen unter 16 Jahren bei öffentlichen Tanzveranstaltungen", .winter, .gesundheit),
            ("Suchtgefahr", "Hinweis auf Suchtgefahr, Verhalten im Umgang mit Alkohol, Drogen u. Ä.", .ganzjaehrig, .gesundheit),
            ("Naturschutz", "Geschützte Pflanzen und Bäume (z. B. Schneeglöckchen, Palmkätzchen) nicht abbrechen oder abreißen. Schutz der Jungtiere in der Natur, Nistkästen für Vögel anbringen, Nester nicht zerstören, kein Abbrennen von Hecken und Rainen, Schutz der Frühblüher.", .fruehjahr, .natur),
            ("Hygienische Verhaltensweisen und Verhütung von Erkältungskrankheiten", "", .herbst, .gesundheit)
        ]
        return liste.enumerated().map { i, t in
            Belehrung(id: sid(i + 1), titel: t.0, hinweis: t.1, eigene: false, zeitraum: t.2.rawValue, kategorie: t.3.rawValue,
                      geaendert: Date(timeIntervalSince1970: 0))
        }
    }()
}

/// Durchgeführte Belehrung in einer Klasse: Datum, fehlende Schüler und deren Nachbelehrung.
struct BelehrungsEintrag: SyncRecord {
    var id = UUID()
    var klasse: UUID
    var belehrung: UUID
    var datum: Date
    var fehlende: [UUID] = []
    /// Schüler-ID → Datum der Nachbelehrung
    var nachbelehrt: [String: Date] = [:]
    var notiz: String = ""
    var geaendert = Date()
    var geloescht = false

    var offen: [UUID] { fehlende.filter { nachbelehrt[$0.uuidString] == nil } }
}

extension SyncStore {
    /// Alle sichtbaren Belehrungen: Standardliste (ggf. bearbeitet), dann eigene.
    var belehrungsListe: [Belehrung] {
        let gespeichert = Dictionary(doc.belehrungen.map { ($0.id, $0) }, uniquingKeysWith: { a, b in a.geaendert > b.geaendert ? a : b })
        let std = Belehrung.standard.map { st -> Belehrung in
            guard var g = gespeichert[st.id] else { return st }
            if g.zeitraum == nil { g.zeitraum = st.zeitraum }
            if g.kategorie == nil { g.kategorie = st.kategorie }
            return g
        }.filter { !$0.geloescht }
        let stdIDs = Set(Belehrung.standard.map(\.id))
        let eigene = doc.belehrungen.aktiv.filter { !stdIDs.contains($0.id) }.sorted { $0.titel.localizedStandardCompare($1.titel) == .orderedAscending }
        return std + eigene
    }

    /// Ausgeblendete Standardbelehrungen (zum Wiederherstellen).
    var ausgeblendeteBelehrungen: [Belehrung] {
        let stdIDs = Set(Belehrung.standard.map(\.id))
        return doc.belehrungen.filter { $0.geloescht && stdIDs.contains($0.id) }
    }

    /// Durchführungen im laufenden Schuljahr.
    func belehrungsEintraege(klasse: UUID, belehrung: UUID) -> [BelehrungsEintrag] {
        let ab = Tag.plus(Schuljahr.beginn, -30)
        return doc.belehrungsEintraege.aktiv.filter { $0.klasse == klasse && $0.belehrung == belehrung && $0.datum >= ab }
            .sorted { $0.datum < $1.datum }
    }
}

// MARK: - Modul

struct BelehrungenView: View {
    enum Ordnung: String, CaseIterable, Identifiable {
        case zeitraum = "Nach Zeitraum", kategorie = "Nach Kategorie"
        var id: String { rawValue }
    }
    @EnvironmentObject private var store: SyncStore
    @AppStorage("v2.belehrungKlasse") private var klasseID = ""
    @AppStorage("v2.belehrungOrdnung") private var ordnung: Ordnung = .zeitraum
    @State private var detail: Belehrung?
    @State private var neu: Belehrung?
    @State private var vorschau: URL?

    /// Belehrungen gibt es nur für Klassen, in denen ich Klassenleitung bin.
    private var klassen: [Klasse] {
        store.doc.klassen.aktiv.filter { $0.klassenleitung == true }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var klasse: Klasse? { klassen.first { $0.id.uuidString == klasseID } ?? klassen.first }

    var body: some View {
        Group {
            if let k = klasse {
                inhalt(k)
                    .sheet(item: $detail) { b in BelehrungDetail(belehrung: b, klasse: k) }
                    .sheet(item: $neu) { b in BelehrungBearbeiten(b: b, istNeu: true) }
                    .pdfVorschau($vorschau)
                    .toolbar {
                        ToolbarItem {
                            Button { neu = Belehrung(titel: "", kategorie: Belehrung.Kategorie.sonstiges.rawValue) } label: {
                                Label("Eigene Belehrung", systemImage: "plus.circle")
                            }
                        }
                        ToolbarItem {
                            Menu {
                                Button("Belehrungsnachweis \(k.name) als PDF", systemImage: "doc.richtext") {
                                    vorschau = BelehrungsNachweis.pdf(store: store, klasse: k)
                                }
                            } label: { Label("Mehr", systemImage: "ellipsis.circle") }
                        }
                    }
            } else {
                ContentUnavailableView("Keine Klasse mit Klassenleitung", systemImage: "person.crop.rectangle.stack",
                                       description: Text("Belehrungen gibt es für deine eigene Klasse. Öffne Einstellungen → Klassen, wähle deine Klasse und schalte „Ich bin Klassenleitung“ ein."))
            }
        }
        .navigationTitle("Belehrungen")
    }

    private func erledigt(_ b: Belehrung, _ k: Klasse) -> Bool { !store.belehrungsEintraege(klasse: k.id, belehrung: b.id).isEmpty }

    private func inhalt(_ k: Klasse) -> some View {
        let liste = store.belehrungsListe
        let fertig = liste.filter { erledigt($0, k) }.count
        let jetzt = liste.filter { $0.zr != .ganzjaehrig && $0.zr.jetzt && !erledigt($0, k) }
        let gruppen: [(titel: String, untertitel: String, symbol: String, farbe: Color, eintraege: [Belehrung])] = {
            switch ordnung {
            case .zeitraum:
                return Belehrung.Zeitraum.allCases.compactMap { z in
                    let e = liste.filter { $0.zr == z }
                    return e.isEmpty ? nil : (z.rawValue, z.zeit + (z.jetzt && z != .ganzjaehrig ? " · jetzt" : ""), z.symbol,
                                              z.jetzt && z != .ganzjaehrig ? Color.accentColor : Color.secondary, e)
                }
            case .kategorie:
                return Belehrung.Kategorie.allCases.compactMap { c in
                    let e = liste.filter { $0.kat == c }
                    return e.isEmpty ? nil : (c.rawValue, "\(e.filter { erledigt($0, k) }.count) von \(e.count) erledigt", c.symbol, c.farbe, e)
                }
            }
        }()
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    if klassen.count > 1 {
                        Picker("Klasse", selection: Binding(get: { k.id.uuidString }, set: { klasseID = $0 })) {
                            ForEach(klassen) { Text($0.name).tag($0.id.uuidString) }
                        }
                        .dropDown(k.name, titel: "Klasse")
                    } else {
                        Text("Klasse \(k.name)").font(.headline)
                    }
                    Picker("Ordnung", selection: $ordnung) {
                        ForEach(Ordnung.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented).fixedSize()
                    Spacer()
                }
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: Double(fertig), total: Double(max(liste.count, 1)))
                    Text("\(fertig) von \(liste.count) Belehrungen in diesem Schuljahr durchgeführt").font(.callout).foregroundStyle(.secondary)
                    if !jetzt.isEmpty {
                        Label("Jetzt fällig: " + jetzt.map(\.titel).joined(separator: ", "), systemImage: "bell.badge")
                            .font(.callout.weight(.semibold)).foregroundStyle(Palette.kupfer)
                    }
                }
                ForEach(gruppen, id: \.titel) { g in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: g.symbol).foregroundStyle(g.farbe)
                            Text(g.titel).font(.title3.weight(.semibold))
                            Text(g.untertitel).font(.callout).foregroundStyle(.secondary)
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 12)], spacing: 12) {
                            ForEach(g.eintraege) { b in
                                Button { detail = b } label: { kachel(b, k) }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                if !store.ausgeblendeteBelehrungen.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Ausgeblendet").font(.headline).foregroundStyle(.secondary)
                        ForEach(store.ausgeblendeteBelehrungen) { b in
                            HStack {
                                Text(b.titel).foregroundStyle(.secondary)
                                Button("Wieder anzeigen") {
                                    var x = b; x.geloescht = false; store.speichere(x, in: \.belehrungen)
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
            .padding()
        }
    }

    private func kachel(_ b: Belehrung, _ k: Klasse) -> some View {
        let e = store.belehrungsEintraege(klasse: k.id, belehrung: b.id)
        let offen = e.flatMap(\.offen).count
        let faellig = e.isEmpty && b.zr != .ganzjaehrig && b.zr.jetzt
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: b.kat.symbol).foregroundStyle(b.kat.farbe)
                Text(b.kat.rawValue).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: e.isEmpty ? "circle" : "checkmark.circle.fill")
                    .foregroundStyle(e.isEmpty ? (faellig ? Palette.kupfer : Color.secondary) : Palette.salbei)
                    .font(.title3)
            }
            Text(b.titel).font(.subheadline.weight(.semibold)).lineLimit(3).multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Label(b.zr == .ganzjaehrig ? "ganzjährig" : b.zr.rawValue + " (" + b.zr.zeit + ")", systemImage: b.zr.symbol)
                    .font(.caption2).foregroundStyle(faellig ? Palette.kupfer : Color.secondary).lineLimit(1)
                Spacer(minLength: 4)
                if b.eigene { Text("eigene").font(.caption2).padding(.horizontal, 5).background(Capsule().fill(.quaternary)) }
            }
            Divider()
            HStack {
                if let letzte = e.last {
                    Text("Belehrt " + letzte.datum.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()))
                        .font(.caption.monospacedDigit()).foregroundStyle(Palette.salbei)
                } else {
                    Text(faellig ? "Jetzt fällig" : "Offen").font(.caption.weight(faellig ? .semibold : .regular))
                        .foregroundStyle(faellig ? Palette.kupfer : Color.secondary)
                }
                Spacer()
                if offen > 0 { Text("\(offen) nachbelehren").font(.caption.weight(.semibold)).foregroundStyle(Palette.kupfer) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.background.secondary))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(faellig ? Palette.kupfer.opacity(0.6) : b.kat.farbe.opacity(0.25), lineWidth: faellig ? 1.5 : 1))
        .contentShape(Rectangle())
    }
}

/// Eine Belehrung in einer Klasse: Durchführungen, Fehlende, Nachbelehrungen.
struct BelehrungDetail: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let belehrung: Belehrung
    let klasse: Klasse
    @State private var eintrag: BelehrungsEintrag?
    @State private var bearbeiten: Belehrung?
    @State private var ausblendenFragen = false

    private func name(_ id: UUID) -> String {
        klasse.schueler?.first { $0.id == id }.map { "\($0.vorname) \($0.nachname)" } ?? "?"
    }

    var body: some View {
        let b = store.belehrungsListe.first { $0.id == belehrung.id } ?? belehrung
        let eintraege = store.belehrungsEintraege(klasse: klasse.id, belehrung: b.id)
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Zeitraum", value: b.zr == .ganzjaehrig ? "Ganzjährig" : "\(b.zr.rawValue) (\(b.zr.zeit))")
                    LabeledContent("Kategorie") { Label(b.kat.rawValue, systemImage: b.kat.symbol).foregroundStyle(b.kat.farbe) }
                    if !b.hinweis.isEmpty { Text(b.hinweis) }
                }
                Section {
                    if eintraege.isEmpty { Text("Noch nicht durchgeführt.").foregroundStyle(.secondary) }
                    ForEach(eintraege) { e in
                        Button { eintrag = e } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Belehrt am " + e.datum.formatted(.dateTime.weekday(.abbreviated).day(.twoDigits).month(.twoDigits).year()))
                                    .fontWeight(.semibold)
                                if e.fehlende.isEmpty {
                                    Text("Alle anwesend").font(.caption).foregroundStyle(.secondary)
                                } else {
                                    ForEach(e.fehlende, id: \.self) { f in
                                        if let d = e.nachbelehrt[f.uuidString] {
                                            Text("\(name(f)): nachbelehrt am \(d.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()))")
                                                .font(.caption).foregroundStyle(.secondary)
                                        } else {
                                            Text("\(name(f)): fehlte, Nachbelehrung offen").font(.caption).foregroundStyle(Palette.kupfer)
                                        }
                                    }
                                }
                                if !e.notiz.isEmpty { Text(e.notiz).font(.caption).foregroundStyle(.secondary) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Button("Belehrung eintragen", systemImage: "checkmark.circle") {
                        eintrag = BelehrungsEintrag(klasse: klasse.id, belehrung: b.id, datum: Tag.start(Date()))
                    }
                } header: {
                    Text("Klasse \(klasse.name)")
                } footer: {
                    Text("Eintrag antippen, um Fehlende nachzubelehren.")
                }
                Section {
                    Button("Belehrung bearbeiten", systemImage: "wrench.and.screwdriver") { bearbeiten = b }
                    Button(b.eigene ? "Belehrung löschen" : "Belehrung ausblenden", systemImage: b.eigene ? "trash" : "eye.slash",
                           role: .destructive) { ausblendenFragen = true }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(b.titel)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
            .sheet(item: $eintrag) { e in BelehrungsEintragBearbeiten(e: e, klasse: klasse, titel: b.titel) }
            .sheet(item: $bearbeiten) { x in BelehrungBearbeiten(b: x, istNeu: false) }
            .confirmationDialog(b.eigene ? "Belehrung für alle Klassen löschen?" : "Belehrung für alle Klassen ausblenden?",
                                isPresented: $ausblendenFragen, titleVisibility: .visible) {
                Button(b.eigene ? "Löschen" : "Ausblenden", role: .destructive) {
                    var x = b; x.geloescht = true
                    store.speichere(x, in: \.belehrungen)
                    dismiss()
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 600, minHeight: 480, idealHeight: 620)
        #endif
    }
}

/// Datum, Fehlende (mit Nachbelehrung) und Notiz einer Durchführung.
struct BelehrungsEintragBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var e: BelehrungsEintrag
    let klasse: Klasse
    let titel: String

    private var istNeu: Bool { !store.doc.belehrungsEintraege.contains { $0.id == e.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Belehrt am", selection: $e.datum, displayedComponents: .date)
                    TextField("Notiz (optional)", text: $e.notiz)
                }
                Section {
                    if klasse.schuelerSortiert.isEmpty {
                        Text("Für diese Klasse sind keine Schüler eingetragen.").foregroundStyle(.secondary)
                    }
                    ForEach(klasse.schuelerSortiert) { s in
                        let fehlt = e.fehlende.contains(s.id)
                        VStack(alignment: .leading, spacing: 6) {
                            Toggle(isOn: Binding(get: { fehlt }, set: { an in
                                if an { e.fehlende.append(s.id) } else { e.fehlende.removeAll { $0 == s.id }; e.nachbelehrt[s.id.uuidString] = nil }
                            })) {
                                Text("\(s.nachname), \(s.vorname)")
                            }
                            if fehlt {
                                let k = s.id.uuidString
                                Toggle(isOn: Binding(get: { e.nachbelehrt[k] != nil },
                                                     set: { e.nachbelehrt[k] = $0 ? Tag.start(Date()) : nil })) {
                                    Text("Nachbelehrt").font(.callout)
                                }
                                .padding(.leading, 20)
                                if let d = e.nachbelehrt[k] {
                                    DatePicker("Nachbelehrt am", selection: Binding(get: { d }, set: { e.nachbelehrt[k] = Tag.start($0) }),
                                               displayedComponents: .date)
                                        .font(.callout)
                                        .padding(.leading, 20)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Gefehlt")
                } footer: {
                    Text("Schalter an = Schüler fehlte. Nachbelehrung später hier abhaken.")
                }
                if !istNeu {
                    Section {
                        Button("Eintrag löschen", role: .destructive) { store.loesche(e, in: \.belehrungsEintraege); dismiss() }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(titel)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { e.datum = Tag.start(e.datum); store.speichere(e, in: \.belehrungsEintraege); dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 540, minHeight: 520, idealHeight: 680)
        #endif
    }
}

/// Eigene Belehrung anlegen oder eine bestehende bearbeiten.
struct BelehrungBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var b: Belehrung
    let istNeu: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("Thema", text: $b.titel)
                TextField("Hinweis (optional)", text: $b.hinweis, axis: .vertical).lineLimit(2...6)
                Picker("Zeitraum", selection: Binding(get: { b.zr }, set: { b.zeitraum = $0.rawValue })) {
                    ForEach(Belehrung.Zeitraum.allCases) { z in
                        Text(z == .ganzjaehrig ? z.rawValue : "\(z.rawValue) (\(z.zeit))").tag(z)
                    }
                }
                .pickerStyle(.menu)
                Picker("Kategorie", selection: Binding(get: { b.kat }, set: { b.kategorie = $0.rawValue })) {
                    ForEach(Belehrung.Kategorie.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.menu)
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Eigene Belehrung" : "Belehrung bearbeiten")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { store.speichere(b, in: \.belehrungen); dismiss() }
                        .disabled(b.titel.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 260)
        #endif
    }
}

// MARK: - PDF

/// Belehrungsnachweis einer Klasse (A4 hoch) wie das Formular der Schule.
@MainActor
enum BelehrungsNachweis {
    struct Zeile: Identifiable {
        let id: UUID
        let titel: String
        let datum: String
        let fehlende: String
        let nachbelehrt: String
    }

    static func zeilen(store: SyncStore, klasse: Klasse) -> [Zeile] {
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year(.twoDigits)
        func name(_ id: UUID) -> String { klasse.schueler?.first { $0.id == id }.map { "\($0.vorname) \($0.nachname)" } ?? "?" }
        return store.belehrungsListe.map { b in
            let e = store.belehrungsEintraege(klasse: klasse.id, belehrung: b.id)
            return Zeile(id: b.id, titel: b.titel + "\n" + b.kat.rawValue + " · " + (b.zr == .ganzjaehrig ? "ganzjährig" : b.zr.rawValue),
                         datum: e.map { $0.datum.formatted(df) }.joined(separator: "\n"),
                         fehlende: e.flatMap(\.fehlende).map(name).joined(separator: ", "),
                         nachbelehrt: e.flatMap { x in x.fehlende.compactMap { f in x.nachbelehrt[f.uuidString].map { "\(name(f)) \($0.formatted(df))" } } }
                            .joined(separator: ", "))
        }
    }

    static func pdf(store: SyncStore, klasse: Klasse) -> URL? {
        let alle = zeilen(store: store, klasse: klasse)
        // Alle Belehrungen auf einer Seite; bei vielen Einträgen wird die Schrift kleiner.
        let seite = AnyView(BelehrungsSeite(klasse: klasse.name, zeilen: alle, seite: 1, von: 1))
        return PDFSchreiber.schreibe("Belehrungsnachweis \(klasse.name)", quer: false, seiten: [seite])
    }
}

struct BelehrungsSeite: View {
    let klasse: String
    let zeilen: [BelehrungsNachweis.Zeile]
    let seite: Int
    let von: Int

    /// Verkleinerung, damit alle Zeilen auf eine A4-Seite passen.
    private var f: CGFloat {
        let zusatz = zeilen.reduce(0) { $0 + max(0, max($1.datum.split(separator: "\n").count, ($1.fehlende.count + $1.nachbelehrt.count) / 60) - 1) }
        let last = CGFloat(zeilen.count) + CGFloat(zusatz) * 0.5
        return last > 16 ? max(0.55, 16 / last) : 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Belehrungen und wichtige Hinweise · Klasse \(klasse)").font(.system(size: 14, weight: .bold))
                    Text("Gesetzlich vorgeschriebene Belehrungen und aktuelle Belehrungsthemen · Stand \(Date().formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()))")
                        .font(.system(size: 8))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    SchulLogoBild(hoehe: 34)
                    Text(Schulprofil.name).font(.system(size: 7, weight: .semibold))
                }
            }
            Grid(alignment: .topLeading, horizontalSpacing: 6, verticalSpacing: 0) {
                GridRow {
                    Text("Belehrung").frame(width: 190, alignment: .leading)
                    Text("Datum").frame(width: 50, alignment: .leading)
                    Text("Fehlende Schüler").frame(width: 130, alignment: .leading)
                    Text("Nachbelehrt (Datum)").frame(width: 140, alignment: .leading)
                }
                .font(.system(size: 8.5, weight: .bold)).padding(.vertical, 3)
                Rectangle().fill(.black).frame(height: 0.8).gridCellUnsizedAxes(.horizontal)
                ForEach(Array(zeilen.enumerated()), id: \.element.id) { i, z in
                    GridRow {
                        Text(z.titel).font(.system(size: 8.5 * f, weight: .semibold)).frame(width: 190, alignment: .leading)
                        Text(z.datum.isEmpty ? "—" : z.datum).frame(width: 50, alignment: .leading)
                        Text(z.fehlende).frame(width: 130, alignment: .leading)
                        Text(z.nachbelehrt).frame(width: 140, alignment: .leading)
                    }
                    .font(.system(size: 8 * f))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 5 * f)
                    .background(i % 2 == 1 ? Color.gray.opacity(0.12) : Color.clear)
                }
            }
            Spacer(minLength: 0)
            HStack {
                Text("Erster Feueralarm innerhalb der ersten 3 Wochen des Schuljahres.")
                Spacer()
                if von > 1 { Text("Seite \(seite) von \(von)") }
            }
            .font(.system(size: 7)).foregroundStyle(.gray)
        }
        .padding(30)
        .foregroundStyle(.black)
        .background(.white)
    }
}
