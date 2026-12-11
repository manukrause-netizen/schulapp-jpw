import SwiftUI

/// Terminübersicht: eigene Termine, Schulmanager-Kalender (Abo), Proben und Ferien.
struct KalenderView: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @State private var ab = Tag.start(Date())
    @State private var bearbeiten: Termin?
    @State private var aboZeigen = false

    struct Zeile: Identifiable {
        let id: String
        let zeit: String
        let titel: String
        let detail: String
        let farbe: Color
        let termin: Termin?
    }

    private func zeilen(am tag: Date) -> [Zeile] {
        var z: [Zeile] = []
        if let f = Schuljahr.ferien(am: tag), Tag.gleich(f.von, tag) || Tag.gleich(tag, ab) {
            z.append(Zeile(id: "f" + f.id, zeit: "", titel: f.name, detail: "bis \(Tag.relativ(f.bis))", farbe: .green, termin: nil))
        }
        for t in store.doc.termine.aktiv where Tag.gleich(t.datum, tag) {
            z.append(Zeile(id: t.id.uuidString, zeit: t.uhrzeit.map { $0.formatted(date: .omitted, time: .shortened) } ?? "",
                           titel: t.titel, detail: t.notiz, farbe: .accentColor, termin: t))
        }
        for e in abo.ereignisse(am: tag) {
            var teile = ["Schulmanager"]
            if !e.kategorie.isEmpty && e.kategorie != "Schulmanager" { teile.append(e.kategorie) }
            if !e.ort.isEmpty { teile.append(e.ort) }
            z.append(Zeile(id: "sm" + e.id, zeit: e.ganztags ? "" : e.beginn.formatted(date: .omitted, time: .shortened),
                           titel: e.istProbe ? "Klassenarbeit: \(e.titel)" : e.titel,
                           detail: teile.joined(separator: " · "),
                           farbe: e.istProbe ? .red : .orange, termin: nil))
        }
        for p in store.doc.proben.aktiv where Tag.gleich(p.datum, tag) {
            z.append(Zeile(id: "p" + p.id.uuidString, zeit: "", titel: "\(p.art.rawValue) \(p.fach)",
                           detail: store.klassenName(p.klasse), farbe: FachFarbe.farbe(p.fach), termin: nil))
        }
        return z.sorted { ($0.zeit.isEmpty ? "" : $0.zeit) < ($1.zeit.isEmpty ? "" : $1.zeit) }
    }

    private var tage: [Date] { (0..<56).map { Tag.plus(ab, $0) } }

    var body: some View {
        List {
            Section {
                DatePicker("Ab", selection: $ab, displayedComponents: .date)
                if let f = abo.fehler {
                    Label(f, systemImage: "exclamationmark.triangle").foregroundStyle(.orange).font(.callout)
                } else if store.doc.einstellungen.aktiveAbos.isEmpty {
                    Button { aboZeigen = true } label: {
                        Label("Schulmanager-Kalender einbinden …", systemImage: "link")
                    }
                }
            }
            ForEach(tage, id: \.self) { tag in
                let z = zeilen(am: tag)
                if !z.isEmpty {
                    Section(tag.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE")))) {
                        ForEach(z) { zeile in
                            Button { if let t = zeile.termin { bearbeiten = t } } label: {
                                HStack(spacing: 10) {
                                    RoundedRectangle(cornerRadius: 2).fill(zeile.farbe).frame(width: 4)
                                    Text(zeile.zeit.isEmpty ? "ganztags" : zeile.zeit)
                                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 60, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(zeile.titel)
                                        if !zeile.detail.isEmpty { Text(zeile.detail).font(.caption).foregroundStyle(.secondary) }
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                if let t = zeile.termin {
                                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(t, in: \.termine) }
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Kalender")
        .refreshable { await abo.laden(store.doc.einstellungen.aktiveAbos, erzwingen: true) }
        .toolbar {
            ToolbarItem {
                Menu {
                    Button("Heute") { ab = Tag.start(Date()) }
                    Button("Schulmanager-Kalender …") { aboZeigen = true }
                    Button("Neu laden") { Task { await abo.laden(store.doc.einstellungen.aktiveAbos, erzwingen: true) } }
                } label: { Label("Optionen", systemImage: "ellipsis.circle") }
            }
            ToolbarItem {
                Button { bearbeiten = Termin(titel: "", datum: ab) } label: { Label("Termin eintragen", systemImage: "plus") }
            }
        }
        .sheet(item: $bearbeiten) { t in
            TerminBearbeiten(termin: t, istNeu: !store.doc.termine.contains { $0.id == t.id })
        }
        .sheet(isPresented: $aboZeigen) { KalenderAboView() }
        .task(id: store.doc.einstellungen.aktiveAbos) { await abo.laden(store.doc.einstellungen.aktiveAbos) }
    }
}

struct TerminBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var termin: Termin
    let istNeu: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("Titel", text: $termin.titel)
                DatePicker("Datum", selection: $termin.datum, displayedComponents: .date)
                Toggle("Mit Uhrzeit", isOn: Binding(get: { termin.uhrzeit != nil },
                                                   set: { termin.uhrzeit = $0 ? (termin.uhrzeit ?? Date()) : nil }))
                if termin.uhrzeit != nil {
                    DatePicker("Uhrzeit", selection: Binding(get: { termin.uhrzeit ?? Date() }, set: { termin.uhrzeit = $0 }),
                               displayedComponents: .hourAndMinute)
                }
                TextField("Notiz", text: $termin.notiz, axis: .vertical).lineLimit(1...5)
                if !istNeu {
                    Button("Termin löschen", role: .destructive) { store.loesche(termin, in: \.termine); dismiss() }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Neuer Termin" : "Termin")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        termin.datum = Tag.start(termin.datum)
                        store.speichere(termin, in: \.termine)
                        dismiss()
                    }
                    .disabled(termin.titel.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 440)
        #endif
    }
}

struct KalenderAboView: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var kategorien: [KalenderKategorie] = []
    @State private var einfuegen = false

    var body: some View {
        NavigationStack {
            Form {
                if kategorien.isEmpty || einfuegen {
                    Section {
                        TextEditor(text: $text)
                            .frame(minHeight: 140)
                            .font(.callout.monospaced())
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                        Button("Übernehmen") {
                            let jg = Set(store.klassen.compactMap(\.jahrgang))
                            let neu = KalenderKategorie.ausText(text, eigeneJahrgaenge: jg)
                            if !neu.isEmpty { kategorien = neu; einfuegen = false; text = "" }
                        }
                        .disabled(text.isEmpty)
                    } header: {
                        Text("Abo-Adressen aus dem Schulmanager einfügen")
                    } footer: {
                        Text("Im Schulmanager Online: Kalender → „Abonnieren“. Dort die ganze Seite „Adressen für das Abonnement“ markieren, kopieren und hier einfügen. Die App erkennt die Kategorien selbst. Ein einzelner Link geht auch.")
                    }
                }
                if !kategorien.isEmpty {
                    Section {
                        ForEach($kategorien) { $k in
                            Toggle(isOn: $k.aktiv) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(k.name)
                                    if k.istProbe { Text("erscheint bei den Probenterminen").font(.caption).foregroundStyle(.secondary) }
                                    else if k.istFerien { Text("Ferien kennt die App schon").font(.caption).foregroundStyle(.secondary) }
                                }
                            }
                        }
                    } header: {
                        Text("Kategorien")
                    } footer: {
                        Text("Klassenarbeiten trägst du im Schulmanager ein. Die App zeigt sie bei den Probenterminen, in „Heute“ und im Kalender, damit nichts doppelt gepflegt wird. Die Links werden verschlüsselt in deiner Sync-Datei gespeichert.")
                    }
                    Section {
                        Button("Neue Liste einfügen …") { einfuegen = true }
                        Button("Alle entfernen", role: .destructive) { kategorien = [] }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Schulmanager-Kalender")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        let k = kategorien
                        store.aendern {
                            $0.einstellungen.kalenderKategorien = k
                            $0.einstellungen.kalenderAbo = nil
                            $0.einstellungen.geaendert = Date()
                        }
                        Task { await abo.laden(store.doc.einstellungen.aktiveAbos, erzwingen: true) }
                        dismiss()
                    }
                }
            }
            .onAppear {
                let e = store.doc.einstellungen
                kategorien = e.kalenderKategorien ?? (e.kalenderAbo.map { [KalenderKategorie(name: "Alle Kategorien", url: $0, aktiv: true)] } ?? [])
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 560)
        #endif
    }
}
