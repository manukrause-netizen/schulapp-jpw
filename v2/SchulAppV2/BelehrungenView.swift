import SwiftUI
import QuickLook

// MARK: - Modell

/// Belehrungsthema. Die Standardliste folgt dem Belehrungsplan der JPW; eigene kommen dazu.
/// Ein gespeicherter Eintrag mit der ID eines Standardthemas überschreibt es (bearbeitet oder ausgeblendet).
struct Belehrung: SyncRecord {
    var id = UUID()
    var titel: String
    var hinweis: String = ""
    var eigene: Bool = true
    var geaendert = Date()
    var geloescht = false

    private static func sid(_ n: Int) -> UUID { UUID(uuidString: String(format: "B0000000-0000-4000-8000-%012d", n))! }

    static let standard: [Belehrung] = [
        ("Feueralarm", "Erster Feueralarm innerhalb der ersten 3 Wochen des Schuljahres. Lehrkräfte werden vorher durch die Schulleitung verständigt; Nachprüfung der Feuerlöscher durch die Schulleitung, Richtlinien für das Verhalten in Schulen bei Bränden und sonstigen Gefahren."),
        ("Gefährlichkeit der Tollwut", ""),
        ("Unfallgefahren beim Baden", ""),
        ("Verhinderung und Bekämpfung von Bränden", ""),
        ("Allgemeine Brandgefahren und Brandgefährdung der Wälder", ""),
        ("Schulunfälle, Unfallverhütung, Sicherheitserziehung und Schülerunfallversicherung", ""),
        ("Sicherheit im naturwissenschaftlichen Unterricht", "Verhalten bei Experimenten"),
        ("Tierschutz", ""),
        ("Gefahren beim Drachensteigen", ""),
        ("Verhalten im Straßenverkehr und Benutzung der öffentlichen Verkehrsmittel", ""),
        ("Verhalten bei der Schülerbeförderung und an Schulbushaltestellen", ""),
        ("Gefahren beim Betreten zugefrorener Gewässer", ""),
        ("Gefahren beim Einlassen mit fremden Personen", ""),
        ("Unfälle durch Sprengstoff", "Umgang mit Räum- und Fundmunition, Umgang mit Zündmitteln und pyrotechnischen Gegenständen"),
        ("Jugendschutzgesetz", "Jugendschutz in Gaststätten, Verbot der Anwesenheit von Kindern und Jugendlichen unter 16 Jahren bei öffentlichen Tanzveranstaltungen"),
        ("Suchtgefahr", "Hinweis auf Suchtgefahr, Verhalten im Umgang mit Alkohol, Drogen u. Ä."),
        ("Naturschutz", "Geschützte Pflanzen und Bäume (z. B. Schneeglöckchen, Palmkätzchen) nicht abbrechen oder abreißen. Schutz der Jungtiere in der Natur, Nistkästen für Vögel anbringen, Nester nicht zerstören, kein Abbrennen von Hecken und Rainen, Schutz der Frühblüher."),
        ("Hygienische Verhaltensweisen und Verhütung von Erkältungskrankheiten", "")
    ].enumerated().map { i, t in
        Belehrung(id: sid(i + 1), titel: t.0, hinweis: t.1, eigene: false, geaendert: Date(timeIntervalSince1970: 0))
    }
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
        let std = Belehrung.standard.map { gespeichert[$0.id] ?? $0 }.filter { !$0.geloescht }
        let stdIDs = Set(Belehrung.standard.map(\.id))
        let eigene = doc.belehrungen.aktiv.filter { !stdIDs.contains($0.id) }.sorted { $0.titel.localizedStandardCompare($1.titel) == .orderedAscending }
        return std + eigene
    }

    /// Ausgeblendete Standardbelehrungen (zum Wiederherstellen).
    var ausgeblendeteBelehrungen: [Belehrung] {
        let stdIDs = Set(Belehrung.standard.map(\.id))
        return doc.belehrungen.filter { $0.geloescht && stdIDs.contains($0.id) }
    }

    func belehrungsEintraege(klasse: UUID, belehrung: UUID) -> [BelehrungsEintrag] {
        doc.belehrungsEintraege.aktiv.filter { $0.klasse == klasse && $0.belehrung == belehrung }.sorted { $0.datum < $1.datum }
    }
}

// MARK: - Modul

struct BelehrungenView: View {
    @EnvironmentObject private var store: SyncStore
    @AppStorage("v2.belehrungKlasse") private var klasseID = ""
    @State private var detail: Belehrung?
    @State private var neu: Belehrung?
    @State private var vorschau: URL?

    private var klassen: [Klasse] {
        store.doc.klassen.aktiv.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var klasse: Klasse? { klassen.first { $0.id.uuidString == klasseID } ?? klassen.first }

    var body: some View {
        Group {
            if let k = klasse {
                let liste = store.belehrungsListe
                let erledigt = liste.filter { !store.belehrungsEintraege(klasse: k.id, belehrung: $0.id).isEmpty }.count
                List {
                    Section {
                        Picker("Klasse", selection: Binding(get: { k.id.uuidString }, set: { klasseID = $0 })) {
                            ForEach(klassen) { Text($0.name).tag($0.id.uuidString) }
                        }
                        .pickerStyle(.menu)
                        ProgressView(value: Double(erledigt), total: Double(max(liste.count, 1))) {
                            Text("\(erledigt) von \(liste.count) Belehrungen durchgeführt").font(.callout)
                        }
                    }
                    Section("Belehrungen") {
                        ForEach(liste) { b in
                            Button { detail = b } label: { zeile(b, k) }
                                .buttonStyle(.plain)
                        }
                    }
                    if !store.ausgeblendeteBelehrungen.isEmpty {
                        Section("Ausgeblendet") {
                            ForEach(store.ausgeblendeteBelehrungen) { b in
                                HStack {
                                    Text(b.titel).foregroundStyle(.secondary)
                                    Spacer()
                                    Button("Wieder anzeigen") {
                                        var x = b; x.geloescht = false; store.speichere(x, in: \.belehrungen)
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                }
                .sheet(item: $detail) { b in BelehrungDetail(belehrung: b, klasse: k) }
                .sheet(item: $neu) { b in BelehrungBearbeiten(b: b, istNeu: true) }
                .quickLookPreview($vorschau)
                .toolbar {
                    ToolbarItem {
                        Button { neu = Belehrung(titel: "") } label: { Label("Eigene Belehrung", systemImage: "plus") }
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
                ContentUnavailableView("Keine Klassen", systemImage: "person.3",
                                       description: Text("Lege zuerst unter Einstellungen → Klassen eine Klasse an."))
            }
        }
        .navigationTitle("Belehrungen")
    }

    private func zeile(_ b: Belehrung, _ k: Klasse) -> some View {
        let e = store.belehrungsEintraege(klasse: k.id, belehrung: b.id)
        let offen = e.flatMap(\.offen).count
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: e.isEmpty ? "circle" : "checkmark.circle.fill")
                .foregroundStyle(e.isEmpty ? Color.secondary : Color.green)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(b.titel).fontWeight(.semibold)
                    if b.eigene { Text("eigene").font(.caption2).padding(.horizontal, 5).background(Capsule().fill(.quaternary)) }
                }
                if !b.hinweis.isEmpty { Text(b.hinweis).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                if let letzte = e.last {
                    Text(letzte.datum.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year())).font(.callout.monospacedDigit())
                } else {
                    Text("offen").font(.callout).foregroundStyle(.secondary)
                }
                if offen > 0 { Text("\(offen) nachbelehren").font(.caption.weight(.semibold)).foregroundStyle(.orange) }
            }
        }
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
                if !b.hinweis.isEmpty { Section { Text(b.hinweis) } }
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
                                            Text("\(name(f)): fehlte, Nachbelehrung offen").font(.caption).foregroundStyle(.orange)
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
                    Button("Belehrung bearbeiten", systemImage: "pencil") { bearbeiten = b }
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
            return Zeile(id: b.id, titel: b.titel,
                         datum: e.map { $0.datum.formatted(df) }.joined(separator: "\n"),
                         fehlende: e.flatMap(\.fehlende).map(name).joined(separator: ", "),
                         nachbelehrt: e.flatMap { x in x.fehlende.compactMap { f in x.nachbelehrt[f.uuidString].map { "\(name(f)) \($0.formatted(df))" } } }
                            .joined(separator: ", "))
        }
    }

    static func pdf(store: SyncStore, klasse: Klasse) -> URL? {
        let alle = zeilen(store: store, klasse: klasse)
        let teile = stride(from: 0, to: max(alle.count, 1), by: 14).map { Array(alle[$0..<min($0 + 14, alle.count)]) }
        let seiten = teile.enumerated().map { i, t in
            AnyView(BelehrungsSeite(klasse: klasse.name, zeilen: t, seite: i + 1, von: teile.count))
        }
        return PDFSchreiber.schreibe("Belehrungsnachweis \(klasse.name)", quer: false, seiten: seiten)
    }
}

struct BelehrungsSeite: View {
    let klasse: String
    let zeilen: [BelehrungsNachweis.Zeile]
    let seite: Int
    let von: Int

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
                    Image("SchulLogo").resizable().interpolation(.high).scaledToFit().frame(height: 34)
                    Text("Johann-Peter-Wagner-Mittelschule Theres").font(.system(size: 7, weight: .semibold))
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
                        Text(z.titel).font(.system(size: 8.5, weight: .semibold)).frame(width: 190, alignment: .leading)
                        Text(z.datum.isEmpty ? "—" : z.datum).frame(width: 50, alignment: .leading)
                        Text(z.fehlende).frame(width: 130, alignment: .leading)
                        Text(z.nachbelehrt).frame(width: 140, alignment: .leading)
                    }
                    .font(.system(size: 8))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 5)
                    .background(i % 2 == 1 ? Color.gray.opacity(0.12) : Color.clear)
                }
            }
            Spacer(minLength: 0)
            HStack {
                Text("Erster Feueralarm innerhalb der ersten 3 Wochen des Schuljahres.")
                Spacer()
                Text("Seite \(seite) von \(von)")
            }
            .font(.system(size: 7)).foregroundStyle(.gray)
        }
        .padding(30)
        .foregroundStyle(.black)
        .background(.white)
    }
}
