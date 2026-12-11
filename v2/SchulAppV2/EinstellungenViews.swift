import SwiftUI

// MARK: - Klassen

struct KlassenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var bearbeiten: Klasse?

    private var klassen: [Klasse] {
        store.doc.klassen.aktiv.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        List {
            if klassen.isEmpty {
                ContentUnavailableView("Noch keine Klassen", systemImage: "person.3",
                                       description: Text("Lege deine Klassen mit ihren Fächern an. Sie werden in allen Modulen verwendet."))
            }
            ForEach(klassen) { k in
                Button { bearbeiten = k } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(k.name).font(.headline)
                        Text("\(k.schueler?.count ?? 0) Schüler · " + (k.faecher.isEmpty ? "keine Fächer" : k.faecher.joined(separator: ", ")))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(k, in: \.klassen) }
                }
                .swipeActions {
                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(k, in: \.klassen) }
                }
            }
        }
        .navigationTitle("Klassen")
        .toolbar {
            Button { bearbeiten = Klasse(name: "") } label: { Label("Klasse hinzufügen", systemImage: "plus") }
        }
        .sheet(item: $bearbeiten) { k in
            KlasseBearbeitenView(klasse: k) { store.speichere($0, in: \.klassen) }
        }
    }
}

struct KlasseBearbeitenView: View {
    @Environment(\.dismiss) private var dismiss
    @State var klasse: Klasse
    let fertig: (Klasse) -> Void
    @State private var vorname = ""
    @State private var nachname = ""
    @State private var einfuegen = false
    @State private var text = ""

    private func hinzufuegen() {
        let v = vorname.trimmingCharacters(in: .whitespaces), n = nachname.trimmingCharacters(in: .whitespaces)
        guard !v.isEmpty || !n.isEmpty else { return }
        klasse.schueler = (klasse.schueler ?? []) + [Schueler(vorname: v, nachname: n)]
        vorname = ""; nachname = ""
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name, z. B. 7a", text: $klasse.name)
                Section {
                    ForEach(klasse.schuelerSortiert) { s in
                        Text(s.name)
                            .swipeActions {
                                Button("Entfernen", systemImage: "trash", role: .destructive) {
                                    klasse.schueler?.removeAll { $0.id == s.id }
                                }
                            }
                            .contextMenu {
                                Button("Entfernen", systemImage: "trash", role: .destructive) {
                                    klasse.schueler?.removeAll { $0.id == s.id }
                                }
                            }
                    }
                    HStack {
                        TextField("Vorname", text: $vorname)
                        TextField("Nachname", text: $nachname).onSubmit(hinzufuegen)
                        Button { hinzufuegen() } label: { Image(systemName: "plus.circle.fill") }
                            .buttonStyle(.borderless)
                            .disabled(vorname.isEmpty && nachname.isEmpty)
                    }
                    if einfuegen {
                        TextEditor(text: $text).frame(minHeight: 120).font(.callout)
                        Button("Namen übernehmen") {
                            klasse.schueler = (klasse.schueler ?? []) + Schueler.ausText(text)
                            text = ""; einfuegen = false
                        }
                        .disabled(text.isEmpty)
                    } else {
                        Button("Liste einfügen …") { einfuegen = true }
                    }
                } header: {
                    Text("Schülerinnen und Schüler (\(klasse.schueler?.count ?? 0))")
                } footer: {
                    Text(einfuegen
                         ? "Eine Person pro Zeile, „Nachname, Vorname“ oder „Vorname Nachname“. Du kannst die Namen z. B. aus einer Tabelle kopieren."
                         : "Nur die Namen. Sie liegen verschlüsselt in deiner Sync-Datei und werden für Listen und Belehrungen gebraucht.")
                }
                Section("Fächer, die du hier unterrichtest") {
                    ForEach(Faecher.alle, id: \.self) { f in
                        Toggle(f, isOn: Binding(
                            get: { klasse.faecher.contains(f) },
                            set: { an in
                                if an { klasse.faecher.append(f) } else { klasse.faecher.removeAll { $0 == f } }
                                klasse.faecher.sort { (Faecher.alle.firstIndex(of: $0) ?? 99) < (Faecher.alle.firstIndex(of: $1) ?? 99) }
                            }))
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(klasse.name.isEmpty ? "Neue Klasse" : klasse.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        klasse.name = klasse.name.trimmingCharacters(in: .whitespaces)
                        fertig(klasse)
                        dismiss()
                    }
                    .disabled(klasse.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 640)
        #endif
    }
}

// MARK: - Sync

struct SyncEinstellungenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var neuFragen = false

    var body: some View {
        Form {
            Section("ByCS-Drive") {
                LabeledContent("Ordner", value: store.ordnerName ?? "–")
                LabeledContent("Zuletzt abgeglichen") {
                    if let d = store.letzterSync {
                        Text(d, format: .dateTime.day().month().hour().minute())
                    } else {
                        Text("noch nie")
                    }
                }
                if let f = store.syncFehler {
                    Label(f, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                }
                Button {
                    Task { await store.sync() }
                } label: {
                    HStack {
                        Label("Jetzt abgleichen", systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        if store.syncLaeuft { ProgressView().controlSize(.small) }
                    }
                }
                .disabled(store.syncLaeuft)
            }
            Section {
                Button("Anderen Ordner oder anderes Sync-Passwort …") { neuFragen = true }
            } footer: {
                Text("Die Daten bleiben dabei auf diesem Gerät erhalten und werden mit dem neuen Ordner zusammengeführt.")
            }
            Section("Datenschutz") {
                Text("Alle Daten werden mit AES-256 verschlüsselt, bevor sie ins ByCS-Drive gelangen. Der Schlüssel entsteht aus deinem Sync-Passwort und verlässt dieses Gerät nicht.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Sync")
        .confirmationDialog("Sync neu einrichten?", isPresented: $neuFragen) {
            Button("Neu einrichten") { store.neuEinrichten() }
        }
    }
}
