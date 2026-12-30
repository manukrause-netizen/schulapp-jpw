import SwiftUI

/// Abhaklisten je Klasse (Elternbriefe, Geld, Material …).
struct ListenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var filter: UUID?
    @State private var archivZeigen = false
    @State private var neu: Liste?

    private var listen: [Liste] {
        store.doc.listen.aktiv
            .filter { filter == nil || $0.klasse == filter }
            .filter { archivZeigen || !($0.archiviert ?? false) }
            .sorted { $0.erstellt > $1.erstellt }
    }

    var body: some View {
        Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else {
                List {
                    if listen.isEmpty {
                        ContentUnavailableView("Keine Listen", systemImage: "checklist",
                                               description: Text("Mit + legst du eine Abhakliste für eine Klasse an, z. B. „Elternbrief zurück“."))
                    }
                    ForEach(listen) { l in
                        NavigationLink(value: l.id) {
                            ListenZeile(liste: l)
                        }
                        .swipeActions {
                            Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(l, in: \.listen) }
                            Button((l.archiviert ?? false) ? "Zurückholen" : "Archivieren", systemImage: "archivebox") {
                                var n = l; n.archiviert = !(l.archiviert ?? false); store.speichere(n, in: \.listen)
                            }
                        }
                        .contextMenu {
                            Button((l.archiviert ?? false) ? "Zurückholen" : "Archivieren", systemImage: "archivebox") {
                                var n = l; n.archiviert = !(l.archiviert ?? false); store.speichere(n, in: \.listen)
                            }
                            Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(l, in: \.listen) }
                        }
                    }
                }
                .navigationDestination(for: UUID.self) { id in ListeDetail(id: id) }
            }
        }
        .navigationTitle("Listen")
        .toolbar {
            ToolbarItem {
                Menu {
                    KlassePicker(klasse: $filter, mitAlle: true)
                    Toggle("Archivierte anzeigen", isOn: $archivZeigen)
                } label: { Label("Optionen", systemImage: "ellipsis.circle") }
            }
            ToolbarItem {
                Button { neu = Liste(klasse: filter ?? store.klassen.first!.id, titel: "") } label: {
                    Label("Liste anlegen", systemImage: "plus.circle")
                }
                .disabled(store.klassen.isEmpty)
            }
        }
        .sheet(item: $neu) { l in NeueListe(liste: l) }
    }
}

struct ListenZeile: View {
    @EnvironmentObject private var store: SyncStore
    let liste: Liste

    var body: some View {
        let schueler = store.klasse(liste.klasse)?.schueler ?? []
        let fertig = schueler.filter { liste.haken[$0.id.uuidString] == true }.count
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(liste.titel).font(.headline)
                Text("\(store.klassenName(liste.klasse)) · \(Tag.relativ(liste.erstellt))").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Gauge(value: Double(fertig), in: 0...Double(max(schueler.count, 1))) {
                EmptyView()
            } currentValueLabel: {
                Text("\(fertig)/\(schueler.count)").font(.caption2.monospacedDigit())
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(fertig == schueler.count && !schueler.isEmpty ? Palette.salbei : .accentColor)
            .scaleEffect(0.8)
        }
    }
}

struct NeueListe: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var liste: Liste
    @State private var klasse: UUID?

    var body: some View {
        NavigationStack {
            Form {
                KlassePicker(klasse: $klasse)
                TextField("Titel, z. B. Elternbrief Wandertag", text: $liste.titel)
                if let k = klasse, (store.klasse(k)?.schueler ?? []).isEmpty {
                    Label("Für diese Klasse sind noch keine Schüler eingetragen (Einstellungen → Klassen).", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Palette.kupfer).font(.callout)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Neue Liste")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Anlegen") {
                        if let klasse { liste.klasse = klasse }
                        liste.erstellt = Date()
                        store.speichere(liste, in: \.listen)
                        dismiss()
                    }
                    .disabled(klasse == nil || liste.titel.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { klasse = liste.klasse }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 260)
        #endif
    }
}

struct ListeDetail: View {
    @EnvironmentObject private var store: SyncStore
    let id: UUID
    @State private var notizFuer: Schueler?
    @State private var notiz = ""

    private var liste: Liste? { store.doc.listen.first { $0.id == id } }

    var body: some View {
        if let l = liste {
            let schueler = store.klasse(l.klasse)?.schuelerSortiert ?? []
            let fertig = schueler.filter { l.haken[$0.id.uuidString] == true }.count
            List {
                Section {
                    ProgressView(value: Double(fertig), total: Double(max(schueler.count, 1))) {
                        Text("\(fertig) von \(schueler.count) abgehakt")
                    }
                }
                Section {
                    ForEach(schueler) { s in
                        let an = l.haken[s.id.uuidString] == true
                        Button { umschalten(l, s) } label: {
                            HStack {
                                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                                    .font(.title3).foregroundStyle(an ? Palette.salbei : .secondary)
                                Text(s.name)
                                Spacer()
                                if let n = l.notizen?[s.id.uuidString], !n.isEmpty {
                                    Text(n).foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Notiz …", systemImage: "note.text") { notiz = l.notizen?[s.id.uuidString] ?? ""; notizFuer = s }
                        }
                        .swipeActions(edge: .leading) {
                            Button("Notiz", systemImage: "note.text") { notiz = l.notizen?[s.id.uuidString] ?? ""; notizFuer = s }
                        }
                    }
                } footer: {
                    Text("Antippen zum Abhaken. Gedrückt halten (Mac: Rechtsklick) für eine Notiz, z. B. einen Betrag.")
                }
                if !schueler.isEmpty && fertig < schueler.count {
                    Section("Fehlt noch") {
                        Text(schueler.filter { l.haken[$0.id.uuidString] != true }.map { "\($0.vorname) \($0.nachname)" }.joined(separator: ", "))
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle(l.titel)
            .alert("Notiz für \(notizFuer?.vorname ?? "")", isPresented: Binding(get: { notizFuer != nil }, set: { if !$0 { notizFuer = nil } })) {
                TextField("Notiz", text: $notiz)
                Button("Sichern") {
                    if let s = notizFuer {
                        var n = l
                        var d = n.notizen ?? [:]
                        d[s.id.uuidString] = notiz.isEmpty ? nil : notiz
                        n.notizen = d
                        store.speichere(n, in: \.listen)
                    }
                    notizFuer = nil
                }
                Button("Abbrechen", role: .cancel) { notizFuer = nil }
            }
        } else {
            ContentUnavailableView("Liste nicht gefunden", systemImage: "questionmark")
        }
    }

    private func umschalten(_ l: Liste, _ s: Schueler) {
        var n = l
        n.haken[s.id.uuidString] = !(l.haken[s.id.uuidString] ?? false)
        store.speichere(n, in: \.listen)
    }
}
