import SwiftUI

struct ProbenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var filter: UUID?
    @State private var bearbeiten: Probe?
    @State private var vergangeneZeigen = false

    private var liste: [Probe] {
        let heute = Tag.start(Date())
        return store.doc.proben.aktiv
            .filter { filter == nil || $0.klasse == filter }
            .filter { vergangeneZeigen || $0.datum >= heute }
            .sorted { $0.datum < $1.datum }
    }

    var body: some View {
        Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else {
                List {
                    if liste.isEmpty {
                        ContentUnavailableView("Keine Probentermine", systemImage: "doc.text.magnifyingglass",
                                               description: Text("Mit + trägst du eine Probe ein."))
                    }
                    ForEach(liste) { p in
                        Button { bearbeiten = p } label: {
                            HStack(spacing: 12) {
                                VStack {
                                    Text(p.datum.formatted(.dateTime.day())).font(.title2.bold())
                                    Text(p.datum.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "de_DE")))).font(.caption)
                                }
                                .frame(width: 48)
                                .foregroundStyle(FachFarbe.farbe(p.fach))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(p.art.rawValue) \(p.fach)").font(.headline)
                                    Text("\(store.klassenName(p.klasse)) · \(Tag.relativ(p.datum))\(p.thema.isEmpty ? "" : " · " + p.thema)")
                                        .font(.callout).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if !store.proben(klasse: p.klasse, am: p.datum, ausser: p.id).isEmpty {
                                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                                        .help("Am selben Tag hat die Klasse noch eine Probe.")
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(p, in: \.proben) }
                        }
                        .contextMenu {
                            Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(p, in: \.proben) }
                        }
                    }
                }
            }
        }
        .navigationTitle("Probentermine")
        .toolbar {
            ToolbarItem {
                Menu {
                    KlassePicker(klasse: $filter, mitAlle: true)
                    Toggle("Vergangene anzeigen", isOn: $vergangeneZeigen)
                } label: { Label("Optionen", systemImage: "ellipsis.circle") }
            }
            ToolbarItem {
                Button {
                    bearbeiten = Probe(klasse: filter ?? store.klassen.first!.id, fach: "", art: .probe,
                                       datum: Schuljahr.naechsterSchultag(nach: Tag.plus(Date(), 6)))
                } label: { Label("Probe eintragen", systemImage: "plus") }
                .disabled(store.klassen.isEmpty)
            }
        }
        .sheet(item: $bearbeiten) { p in
            ProbeBearbeiten(probe: p, istNeu: !store.doc.proben.contains { $0.id == p.id })
        }
    }
}

struct ProbeBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var probe: Probe
    let istNeu: Bool
    @State private var klasse: UUID?

    private var gleicherTag: [Probe] {
        guard let klasse else { return [] }
        return store.proben(klasse: klasse, am: probe.datum, ausser: probe.id)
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
        .frame(minWidth: 460, minHeight: 400)
        #endif
    }
}
