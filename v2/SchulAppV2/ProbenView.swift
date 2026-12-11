import SwiftUI

struct ProbenView: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @State private var filter: UUID?
    @State private var bearbeiten: Probe?
    @State private var vergangeneZeigen = false
    @State private var aboZeigen = false

    private var liste: [ProbenZeile] {
        let heute = Tag.start(Date())
        return store.probenZeilen(abo: abo, klasse: filter).filter { vergangeneZeigen || $0.datum >= heute }
    }

    var body: some View {
        Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else {
                List {
                    if !store.doc.einstellungen.aktiveAbos.contains(where: \.istProbe) {
                        Section {
                            Button { aboZeigen = true } label: {
                                Label("Klassenarbeiten aus dem Schulmanager anzeigen …", systemImage: "link")
                            }
                        } footer: {
                            Text("Dann trägst du Klassenarbeiten nur im Schulmanager ein, und sie erscheinen hier automatisch.")
                        }
                    }
                    if liste.isEmpty {
                        ContentUnavailableView("Keine Probentermine", systemImage: "doc.text.magnifyingglass",
                                               description: Text("Klassenarbeiten aus dem Schulmanager erscheinen hier automatisch. Mit + trägst du zusätzlich eigene ein."))
                    }
                    ForEach(liste) { z in zeile(z) }
                }
                .refreshable { await abo.laden(store.doc.einstellungen.aktiveAbos, erzwingen: true) }
            }
        }
        .navigationTitle("Probentermine")
        .toolbar {
            ToolbarItem {
                Menu {
                    KlassePicker(klasse: $filter, mitAlle: true)
                    Toggle("Vergangene anzeigen", isOn: $vergangeneZeigen)
                    Button("Schulmanager-Kategorien …") { aboZeigen = true }
                } label: { Label("Optionen", systemImage: "ellipsis.circle") }
            }
            ToolbarItem {
                Button {
                    bearbeiten = Probe(klasse: filter ?? store.klassen.first!.id, fach: "", art: .probe,
                                       datum: Schuljahr.naechsterSchultag(nach: Tag.plus(Date(), 6)))
                } label: { Label("Eigene Probe eintragen", systemImage: "plus") }
                .disabled(store.klassen.isEmpty)
            }
        }
        .sheet(item: $bearbeiten) { p in
            ProbeBearbeiten(probe: p, istNeu: !store.doc.proben.contains { $0.id == p.id })
        }
        .sheet(isPresented: $aboZeigen) { KalenderAboView() }
        .task { await abo.laden(store.doc.einstellungen.aktiveAbos) }
    }

    private func zeile(_ z: ProbenZeile) -> some View {
        Button { if let p = z.probe { bearbeiten = p } } label: {
            HStack(spacing: 12) {
                VStack {
                    Text(z.datum.formatted(.dateTime.day())).font(.title2.bold())
                    Text(z.datum.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "de_DE")))).font(.caption)
                }
                .frame(width: 48)
                .foregroundStyle(z.farbe)
                VStack(alignment: .leading, spacing: 2) {
                    Text(z.titel).font(.headline)
                    Text([z.klasse, Tag.relativ(z.datum), z.detail].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if let p = z.probe, !store.proben(klasse: p.klasse, am: p.datum, ausser: p.id).isEmpty {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        .help("Am selben Tag hat die Klasse noch eine Probe.")
                } else if z.probe == nil {
                    Image(systemName: "building.columns").foregroundStyle(.secondary).help("aus dem Schulmanager")
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions {
            if let p = z.probe {
                Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(p, in: \.proben) }
            }
        }
        .contextMenu {
            if let p = z.probe {
                Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(p, in: \.proben) }
            }
        }
    }
}

struct ProbeBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @Environment(\.dismiss) private var dismiss
    @State var probe: Probe
    let istNeu: Bool
    @State private var klasse: UUID?

    private var gleicherTag: [Probe] {
        guard let klasse else { return [] }
        return store.proben(klasse: klasse, am: probe.datum, ausser: probe.id)
    }

    private var schulmanagerAmTag: [KalenderAbo.Ereignis] {
        let jg = klasse.flatMap { store.klasse($0)?.jahrgang }
        return abo.klassenarbeiten(jahrgang: jg).filter { Tag.gleich($0.beginn, probe.datum) }
    }

    private var gleicheWoche: [Probe] {
        guard let klasse else { return [] }
        return store.proben(klasse: klasse, inWocheVon: probe.datum, ausser: probe.id)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    KlassePicker(klasse: $klasse)
                    FachPicker(klasse: klasse, fach: $probe.fach)
                    Picker("Art", selection: $probe.art) {
                        ForEach(Probe.Art.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.menu)
                    DatePicker("Datum", selection: $probe.datum, displayedComponents: .date)
                    TextField("Thema (optional)", text: $probe.thema)
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if !Schuljahr.istSchultag(probe.datum) {
                            Label("Dieser Tag ist kein Schultag.", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                        }
                        if !gleicherTag.isEmpty {
                            Label("Am selben Tag schreibt die Klasse schon: \(gleicherTag.map { "\($0.art.rawValue) \($0.fach)" }.joined(separator: ", ")).",
                                  systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                        }
                        if !schulmanagerAmTag.isEmpty {
                            Label("Im Schulmanager steht an diesem Tag: \(schulmanagerAmTag.map(\.titel).joined(separator: ", ")).",
                                  systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                        }
                        if !gleicheWoche.isEmpty {
                            Text("In dieser Woche hat die Klasse schon \(gleicheWoche.count) weitere Probe(n).").foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Neue Probe" : "Probe")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        if let klasse { probe.klasse = klasse }
                        probe.datum = Tag.start(probe.datum)
                        store.speichere(probe, in: \.proben)
                        dismiss()
                    }
                    .disabled(klasse == nil || probe.fach.isEmpty)
                }
            }
            .onAppear { klasse = probe.klasse }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 520, minHeight: 520, idealHeight: 580)
        #endif
    }
}
