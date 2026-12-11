import SwiftUI

struct HausaufgabenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var filter: UUID?
    @State private var bearbeiten: Hausaufgabe?
    @State private var alteZeigen = false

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
                Button { bearbeiten = neue() } label: { Label("Hausaufgabe eintragen", systemImage: "plus") }
                    .disabled(store.klassen.isEmpty)
            }
        }
        .sheet(item: $bearbeiten) { h in
            HausaufgabeBearbeiten(ha: h, istNeu: !store.doc.hausaufgaben.contains { $0.id == h.id })
                .presentationDetents([.large])
        }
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
