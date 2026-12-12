import SwiftUI

struct HausaufgabenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var filter: UUID?
    @State private var bearbeiten: Hausaufgabe?
    @State private var alteZeigen = false
    @State private var kontrolle: KontrollStart?

    struct KontrollStart: Identifiable { let id = UUID(); let klasse: UUID; let auswahl: Set<UUID> }

    private var liste: [Hausaufgabe] {
        let heute = Tag.start(Date())
        return store.doc.hausaufgaben.aktiv
            .filter { filter == nil || $0.klasse == filter }
            .filter { alteZeigen || $0.faellig >= Tag.plus(heute, -7) }
            .sorted { $0.faellig < $1.faellig }
    }

    private var gruppen: [(tag: Date, eintraege: [Hausaufgabe])] {
        Dictionary(grouping: liste) { Tag.start($0.faellig) }
            .map { ($0.key, $0.value) }
            .sorted { $0.tag < $1.tag }
    }

    var body: some View {
        Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else {
                List {
                    if liste.isEmpty {
                        ContentUnavailableView("Keine Hausaufgaben", systemImage: "pencil.and.list.clipboard",
                                               description: Text("Mit + trägst du eine Hausaufgabe ein."))
                    }
                    ForEach(gruppen, id: \.tag) { g in
                        Section("fällig \(Tag.relativ(g.tag))") {
                            ForEach(g.eintraege) { h in zeile(h) }
                        }
                    }
                }
            }
        }
        .navigationTitle("Hausaufgaben")
        .toolbar {
            ToolbarItem {
                Menu {
                    KlassePicker(klasse: $filter, mitAlle: true)
                    Toggle("Ältere anzeigen", isOn: $alteZeigen)
                } label: { Label("Optionen", systemImage: "ellipsis.circle") }
            }
            ToolbarItem {
                Button {
                    kontrolle = KontrollStart(klasse: filter ?? store.klassen.first!.id, auswahl: [])
                } label: { Label("Hausaufgaben kontrollieren", systemImage: "checklist.checked") }
                    .disabled(store.klassen.isEmpty)
                    .help("Abhaken, wer die Hausaufgabe vorgezeigt hat")
            }
            ToolbarItem {
                Button { bearbeiten = neue() } label: { Label("Hausaufgabe eintragen", systemImage: "plus") }
                    .disabled(store.klassen.isEmpty)
            }
        }
        .sheet(item: $bearbeiten) { h in
            HausaufgabeBearbeiten(ha: h, istNeu: !store.doc.hausaufgaben.contains { $0.id == h.id })
                .presentationDetents([.large])
        }
        .sheet(item: $kontrolle) { k in HausaufgabenKontrolle(klasse: k.klasse, auswahl: k.auswahl) }
    }

    private func neue() -> Hausaufgabe {
        let heute = Tag.start(Date())
        let k = filter ?? store.klassen.first!.id
        return Hausaufgabe(klasse: k, fach: "", text: "", gestellt: heute,
                           faellig: Schuljahr.naechsterSchultag(nach: heute))
    }

    private func zeile(_ h: Hausaufgabe) -> some View {
        Button { bearbeiten = h } label: {
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(h.fach)).frame(width: 4)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(store.klassenName(h.klasse)) · \(h.fach)").font(.caption).foregroundStyle(.secondary)
                    Text(h.text)
                }
                Spacer()
                if let v = h.vorgezeigt, let k = store.klasse(h.klasse), let n = k.schueler?.count, n > 0 {
                    Text("\(v.values.filter { $0 }.count)/\(n)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                if h.kontrolliert == true {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.green).accessibilityLabel("kontrolliert")
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading) {
            Button(h.kontrolliert == true ? "Nicht kontrolliert" : "Kontrolliert", systemImage: "checkmark.seal") {
                var n = h; n.kontrolliert = !(h.kontrolliert ?? false); store.speichere(n, in: \.hausaufgaben)
            }
            .tint(.green)
        }
        .swipeActions {
            Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(h, in: \.hausaufgaben) }
        }
        .contextMenu {
            Button("Kontrollieren …", systemImage: "checklist.checked") {
                kontrolle = KontrollStart(klasse: h.klasse, auswahl: [h.id])
            }
            Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(h, in: \.hausaufgaben) }
        }
    }
}

struct HausaufgabeBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var ha: Hausaufgabe
    let istNeu: Bool
    @State private var klasse: UUID?
    @State private var faelligAngepasst = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    KlassePicker(klasse: $klasse)
                    FachPicker(klasse: klasse, fach: $ha.fach)
                }
                Section("Aufgabe") {
                    TextField("z. B. Buch S. 42 Nr. 3", text: $ha.text, axis: .vertical)
                        .lineLimit(3...8)
                        .labelsHidden()
                }
                Section {
                    DatePicker("Gestellt am", selection: $ha.gestellt, displayedComponents: .date)
                    DatePicker("Fällig am", selection: Binding(get: { ha.faellig }, set: { ha.faellig = $0; faelligAngepasst = true }),
                               displayedComponents: .date)
                    if let k = klasse, !ha.fach.isEmpty,
                       let n = store.naechsteStunde(klasse: k, fach: ha.fach, nach: ha.gestellt) {
                        Button("Nächste \(ha.fach)-Stunde: \(Tag.relativ(n))") { ha.faellig = n; faelligAngepasst = true }
                    }
                    Toggle("Kontrolliert", isOn: Binding(get: { ha.kontrolliert ?? false }, set: { ha.kontrolliert = $0 }))
                } footer: {
                    if !Schuljahr.istSchultag(ha.faellig) {
                        Label("Der Fälligkeitstag ist kein Schultag.", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Neue Hausaufgabe" : "Hausaufgabe")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        if let klasse { ha.klasse = klasse }
                        ha.gestellt = Tag.start(ha.gestellt)
                        ha.faellig = Tag.start(ha.faellig)
                        store.speichere(ha, in: \.hausaufgaben)
                        dismiss()
                    }
                    .disabled(klasse == nil || ha.fach.isEmpty || ha.text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { klasse = ha.klasse }
            .onChange(of: ha.fach) { _, fach in
                // Bei neuen Hausaufgaben automatisch die nächste Stunde des Fachs als Fälligkeit vorschlagen.
                guard istNeu, !faelligAngepasst, let k = klasse,
                      let n = store.naechsteStunde(klasse: k, fach: fach, nach: ha.gestellt) else { return }
                ha.faellig = n
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 520, minHeight: 600, idealHeight: 640)
        #endif
    }
}

/// Hausaufgabenkontrolle: abhaken, wer vorgezeigt hat, auch für mehrere Hausaufgaben gleichzeitig.
struct HausaufgabenKontrolle: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var klasse: UUID
    @State var auswahl: Set<UUID>
    /// Hausaufgabe → (Schüler → vorgezeigt)
    @State private var haken: [UUID: [String: Bool]] = [:]
    @State private var vergessenEintragen = true

    /// Hausaufgaben der Klasse aus den letzten zwei Wochen und bis morgen.
    private var kandidaten: [Hausaufgabe] {
        let heute = Tag.start(Date())
        return store.doc.hausaufgaben.aktiv
            .filter { $0.klasse == klasse && $0.faellig >= Tag.plus(heute, -14) && $0.faellig <= Tag.plus(heute, 1) || auswahl.contains($0.id) }
            .sorted { $0.faellig > $1.faellig }
    }
    private var gewaehlt: [Hausaufgabe] { kandidaten.filter { auswahl.contains($0.id) }.sorted { $0.faellig < $1.faellig } }
    private var schueler: [Schueler] { store.klasse(klasse)?.schuelerSortiert ?? [] }

    private func an(_ h: Hausaufgabe, _ s: Schueler) -> Bool {
        haken[h.id]?[s.id.uuidString] ?? h.vorgezeigt?[s.id.uuidString] ?? false
    }
    private func setze(_ h: Hausaufgabe, _ s: Schueler, _ wert: Bool) {
        var d = haken[h.id] ?? h.vorgezeigt ?? [:]
        d[s.id.uuidString] = wert
        haken[h.id] = d
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    KlassePicker(klasse: Binding(get: { klasse }, set: { if let k = $0 { klasse = k; auswahl = []; haken = [:] } }))
                    if kandidaten.isEmpty { Text("Keine Hausaufgaben in den letzten zwei Wochen.").foregroundStyle(.secondary) }
                    ForEach(kandidaten) { h in
                        Toggle(isOn: Binding(get: { auswahl.contains(h.id) },
                                             set: { if $0 { auswahl.insert(h.id) } else { auswahl.remove(h.id) } })) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(h.fach) · fällig \(Tag.relativ(h.faellig))").font(.caption).foregroundStyle(.secondary)
                                Text(h.text).lineLimit(2)
                            }
                        }
                    }
                } header: {
                    Text("Welche Hausaufgaben kontrollierst du?")
                }
                if !gewaehlt.isEmpty {
                    if schueler.isEmpty {
                        Section { Text("Für diese Klasse sind noch keine Schüler eingetragen (Klassen → Klasse antippen).").foregroundStyle(.secondary) }
                    } else {
                        Section {
                            ForEach(schueler) { s in
                                HStack {
                                    Text(s.name).lineLimit(1)
                                    Spacer()
                                    ForEach(Array(gewaehlt.enumerated()), id: \.element.id) { i, h in
                                        Button { setze(h, s, !an(h, s)) } label: {
                                            Image(systemName: an(h, s) ? "checkmark.circle.fill" : "circle")
                                                .font(.title2)
                                                .foregroundStyle(an(h, s) ? Color.green : Color.secondary)
                                                .frame(width: 44)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("\(s.name), Hausaufgabe \(i + 1) vorgezeigt")
                                    }
                                }
                            }
                        } header: {
                            HStack {
                                Text("Vorgezeigt")
                                Spacer()
                                ForEach(Array(gewaehlt.enumerated()), id: \.element.id) { i, h in
                                    Menu {
                                        Text(h.text)
                                        Button("Alle vorgezeigt") { schueler.forEach { setze(h, $0, true) } }
                                        Button("Alle zurücksetzen") { schueler.forEach { setze(h, $0, false) } }
                                    } label: {
                                        Text("HA \(i + 1)").font(.caption.bold()).frame(width: 44)
                                    }
                                    .menuStyle(.button)
                                    .buttonStyle(.borderless)
                                    .fixedSize()
                                    .help(h.fach + ": " + h.text)
                                }
                            }
                        } footer: {
                            VStack(alignment: .leading, spacing: 2) {
                                ForEach(Array(gewaehlt.enumerated()), id: \.element.id) { i, h in
                                    Text("HA \(i + 1): \(h.fach) – \(h.text)").lineLimit(1)
                                }
                            }
                        }
                        Section {
                            Toggle("Wer nicht vorgezeigt hat, bekommt „Hausaufgabe vergessen“", isOn: $vergessenEintragen)
                        } footer: {
                            Text("Der Eintrag erscheint im Modul Schüler beim jeweiligen Kind. Bereits vorhandene Einträge werden nicht doppelt angelegt.")
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Hausaufgaben kontrollieren")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { speichern(); dismiss() }.disabled(gewaehlt.isEmpty || schueler.isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 560, idealWidth: 640, minHeight: 640, idealHeight: 760)
        #endif
    }

    private func speichern() {
        let jetzt = Date()
        let kinder = schueler
        let has = gewaehlt
        store.aendern { d in
            for h in has {
                guard let i = d.hausaufgaben.firstIndex(where: { $0.id == h.id }) else { continue }
                var v = haken[h.id] ?? h.vorgezeigt ?? [:]
                for s in kinder where v[s.id.uuidString] == nil { v[s.id.uuidString] = false }
                d.hausaufgaben[i].vorgezeigt = v
                d.hausaufgaben[i].kontrolliert = true
                d.hausaufgaben[i].geaendert = jetzt
                guard vergessenEintragen else { continue }
                for s in kinder where v[s.id.uuidString] != true {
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
}
