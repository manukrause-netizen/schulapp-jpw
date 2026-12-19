import SwiftUI

/// Klassenstundenplan (Modul Unterricht → „…“ → „Klassenstundenplan …“): der Stundenplan der Schüler einer Klasse
/// mit allen Fächern, Lehrkräften und Räumen. Er geht mit den Hausaufgaben in die Klassendatei im ByCS-Drive
/// (Space „Hausaufgaben <Klasse>“) und erscheint im Schülerheft. Keine Schülerdaten.
struct KlassenStundenplanView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var ordner = KlassenOrdner.shared
    @ObservedObject private var byCS = KlassenByCS.shared
    @AppStorage("v2.klassenplanKlasse") private var klasseID = ""
    @State private var bearbeiten: KlassenStunde?
    @State private var leerenFragen = false

    private var klasse: Klasse? {
        store.klassen.first { $0.id.uuidString == klasseID }
            ?? store.klassen.first { $0.klassenleitung == true }
            ?? store.klassen.first
    }

    private func eintrag(_ k: Klasse, _ wd: Int, _ st: Int) -> KlassenStunde? {
        store.doc.klassenStunden.aktiv.first { $0.klasse == k.id && $0.wochentag == wd && $0.stunde == st }
    }

    private func eigeneStunden(_ k: Klasse) -> [KlassenStunde] {
        store.doc.klassenStunden.aktiv.filter { $0.klasse == k.id }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let k = klasse {
                    ScrollView(.vertical) {
                        VStack(alignment: .leading, spacing: 12) {
                            kopf(k)
                            hinweise(k)
                            SeitlichVerschiebbar { raster(k) }
                        }
                        .padding()
                    }
                } else {
                    KeineKlassenHinweis()
                }
            }
            .navigationTitle("Klassenstundenplan")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .sheet(item: $bearbeiten) { s in
                KlassenStundeBearbeiten(stunde: s,
                                        istNeu: !store.doc.klassenStunden.contains { $0.id == s.id && !$0.geloescht })
            }
            .confirmationDialog("Ganzen Stundenplan der \(klasse?.name ?? "Klasse") leeren?",
                                isPresented: $leerenFragen, titleVisibility: .visible) {
                Button("Plan leeren", role: .destructive) {
                    guard let k = klasse else { return }
                    store.aendern { d in
                        let jetzt = Date()
                        for i in d.klassenStunden.indices where d.klassenStunden[i].klasse == k.id && !d.klassenStunden[i].geloescht {
                            d.klassenStunden[i].geloescht = true
                            d.klassenStunden[i].geaendert = jetzt
                        }
                    }
                }
            } message: {
                Text("Im Schülerheft ist der Plan danach leer.")
            }
        }
        #if os(macOS)
        .frame(minWidth: 860, idealWidth: 960, minHeight: 640, idealHeight: 720)
        #else
        .grossesBlatt()
        #endif
    }

    // MARK: Kopf

    private func kopf(_ k: Klasse) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Der Stundenplan deiner Schüler mit allen Fächern. Er geht automatisch mit den Hausaufgaben an das Schülerheft der Klasse.")
                .font(.callout).foregroundStyle(.secondary)
                .frame(maxWidth: 640, alignment: .leading)
            HStack(spacing: 12) {
                Picker("Klasse", selection: Binding(get: { k.id.uuidString }, set: { klasseID = $0 })) {
                    ForEach(store.klassen) { Text($0.name).tag($0.id.uuidString) }
                }
                .dropDown(k.name, titel: "Klasse")
                Button { meineStundenUebernehmen(k) } label: {
                    Label("Meine Stunden übernehmen", systemImage: "square.and.arrow.down")
                }
                .disabled(!store.doc.planStunden.aktiv.contains { $0.alleKlassen.contains(k.id) })
                Spacer(minLength: 0)
                Menu {
                    Button("Plan leeren …", systemImage: "trash", role: .destructive) { leerenFragen = true }
                        .disabled(eigeneStunden(k).isEmpty)
                } label: {
                    Label("Mehr", systemImage: "ellipsis.circle")
                }
                .fixedSize()
            }
            .buttonStyle(.bordered)
        }
    }

    /// Hinweise: kein Klassen-Space, Übertragung aus, Plan einer anderen Lehrkraft.
    @ViewBuilder private func hinweise(_ k: Klasse) -> some View {
        let name = k.name.trimmingCharacters(in: .whitespaces)
        if store.doc.einstellungen.schuelerApp?.aktiv != true {
            Label("Die Übertragung an das Schülerheft ist ausgeschaltet (Einstellungen → ByCS-Drive & Abgleich).", systemImage: "info.circle")
                .font(.callout).foregroundStyle(.secondary)
        } else if !ordner.spaces.isEmpty && ordner.spaces[name] == nil {
            Label("Für \(name) gibt es noch keinen Space „\(KlassenOrdner.spaceName(name))“. Ohne ihn kommt der Plan nicht im Schülerheft an.",
                  systemImage: "exclamationmark.triangle")
                .font(.callout).foregroundStyle(Palette.kupfer)
        }
        if let f = byCS.fremderStundenplan(k) {
            let eigenerStand = store.doc.klassenStunden.filter { $0.klasse == k.id }.map(\.geaendert).max()
            let fremderStand = f.plan.standDatum ?? .distantPast
            if eigenerStand.map({ fremderStand > $0 }) ?? true {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "person.2").foregroundStyle(Palette.salbei)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(f.feed.lehrkraft ?? "Eine andere Lehrkraft") schickt bereits einen Stundenplan für \(name) (\(f.plan.stunden.count) Stunden, Stand \(fremderStand.formatted(date: .abbreviated, time: .shortened))).")
                        Text("Das Schülerheft zeigt immer den zuletzt geänderten Plan. Übernimm ihn, wenn du daran weiterarbeiten willst.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button("Übernehmen") { fremdenPlanUebernehmen(k, f.plan) }.buttonStyle(.borderedProminent)
                }
                .font(.callout)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.salbei.opacity(0.12)))
            }
        }
    }

    // MARK: Raster

    private func raster(_ k: Klasse) -> some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                Text("").frame(width: 64)
                ForEach(0..<5, id: \.self) { i in
                    Text(Tag.wochentage[i]).font(.subheadline.weight(.semibold))
                        .frame(minWidth: 100, maxWidth: .infinity)
                }
            }
            ForEach(0..<Schuljahr.stunden.count, id: \.self) { st in
                GridRow {
                    VStack(spacing: 0) {
                        Text("\(st + 1).").font(.headline)
                        Text(Schuljahr.zeit(Schuljahr.stunden[st].beginn)).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(width: 64)
                    ForEach(1...5, id: \.self) { wd in zelle(k, wd, st) }
                }
                ForEach(Array(Schuljahr.pausen(nachStunde: st).enumerated()), id: \.offset) { _, pa in
                    GridRow {
                        PausenKopf(pause: pa)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.secondary.opacity(0.05))
                            .frame(height: 24)
                            .gridCellColumns(5)
                    }
                }
            }
        }
    }

    @ViewBuilder private func zelle(_ k: Klasse, _ wd: Int, _ st: Int) -> some View {
        let e = eintrag(k, wd, st)
        Button {
            bearbeiten = e ?? KlassenStunde(klasse: k.id, wochentag: wd, stunde: st, fach: "")
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                if let e {
                    Text(e.alleFaecher.count > 1 ? Faecher.text(e.alleFaecher) : e.fach)
                        .font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                    let zusatz = [e.lehrkraft, e.raum].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    if !zusatz.isEmpty {
                        Text(zusatz.joined(separator: " · ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                } else {
                    Image(systemName: "plus").foregroundStyle(.tertiary)
                }
            }
            .frame(minWidth: 100, maxWidth: .infinity, minHeight: 58, alignment: e == nil ? .center : .leading)
            .padding(.horizontal, 8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(e.map { FachFarbe.farbe($0.fach).opacity(0.18) } ?? Color.secondary.opacity(0.06)))
            .overlay(alignment: .leading) {
                if let e { RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(e.fach)).frame(width: 4).padding(.vertical, 6) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Übernehmen

    /// Eigene Stunden dieser Klasse aus dem festen Stundenplan eintragen (nur in noch leere Felder).
    private func meineStundenUebernehmen(_ k: Klasse) {
        let name = store.doc.einstellungen.schuelerApp?.name.trimmingCharacters(in: .whitespaces) ?? ""
        let vorhanden = Set(eigeneStunden(k).map { "\($0.wochentag)-\($0.stunde)" })
        let neu = store.doc.planStunden.aktiv
            .filter { $0.alleKlassen.contains(k.id) && !vorhanden.contains("\($0.wochentag)-\($0.stunde)") }
            .map { p in
                KlassenStunde(klasse: k.id, wochentag: p.wochentag, stunde: p.stunde, fach: p.fach,
                              weitereFaecher: (p.weitereFaecher ?? []).isEmpty ? nil : p.weitereFaecher,
                              lehrkraft: name, raum: p.raum)
            }
        guard !neu.isEmpty else { return }
        store.aendern { $0.klassenStunden.append(contentsOf: neu) }
    }

    /// Plan einer anderen Lehrkraft als eigenen übernehmen (ersetzt den bisherigen eigenen Plan der Klasse).
    private func fremdenPlanUebernehmen(_ k: Klasse, _ plan: Klassenfeed.Stundenplan) {
        store.aendern { d in
            let jetzt = Date()
            for i in d.klassenStunden.indices where d.klassenStunden[i].klasse == k.id && !d.klassenStunden[i].geloescht {
                d.klassenStunden[i].geloescht = true
                d.klassenStunden[i].geaendert = jetzt
            }
            for s in plan.stunden where (1...5).contains(s.tag) && s.stunde >= 0 {
                d.klassenStunden.append(KlassenStunde(klasse: k.id, wochentag: s.tag, stunde: s.stunde, fach: s.fach,
                                                      weitereFaecher: s.weitereFaecher, lehrkraft: s.lehrkraft ?? "",
                                                      raum: s.raum ?? "", geaendert: jetzt))
            }
        }
    }
}

/// Eine Stunde im Klassenstundenplan eintragen oder ändern.
struct KlassenStundeBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var stunde: KlassenStunde
    let istNeu: Bool
    @State private var faecher: [String] = []

    /// Schon verwendete Namen von Lehrkräften (dieser Klasse zuerst) und der eigene Name.
    private var lehrkraftVorschlaege: [String] {
        var namen: [String] = []
        let eigene = store.doc.einstellungen.schuelerApp?.name.trimmingCharacters(in: .whitespaces) ?? ""
        let klasse = store.doc.klassenStunden.aktiv.filter { $0.klasse == stunde.klasse }
        let andere = store.doc.klassenStunden.aktiv.filter { $0.klasse != stunde.klasse }
        for n in [eigene] + (klasse + andere).map({ $0.lehrkraft.trimmingCharacters(in: .whitespaces) })
        where !n.isEmpty && !namen.contains(n) { namen.append(n) }
        return namen
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Zeit", value: "\(Tag.wochentage[stunde.wochentag - 1]), \(stunde.stunde + 1). Stunde")
                    FaecherAuswahl(faecher: $faecher)
                    HStack {
                        TextField("Lehrkraft (z. B. Hr. Krause)", text: $stunde.lehrkraft)
                        if !lehrkraftVorschlaege.isEmpty {
                            Menu {
                                ForEach(lehrkraftVorschlaege, id: \.self) { n in Button(n) { stunde.lehrkraft = n } }
                            } label: {
                                Image(systemName: "person.crop.circle.badge.plus")
                            }
                            .menuIndicator(.hidden)
                            .fixedSize()
                            .accessibilityLabel("Lehrkraft auswählen")
                        }
                    }
                    TextField("Raum (optional)", text: $stunde.raum)
                } footer: {
                    Text("Mehrere Fächer ankreuzen, wenn die Klasse geteilt ist, z. B. Religion / Ethik oder das Wahlpflichtfach. Die Schüler sehen Fach, Lehrkraft und Raum.")
                }
                if !istNeu {
                    Section {
                        Button("Stunde entfernen", role: .destructive) {
                            store.loesche(stunde, in: \.klassenStunden)
                            dismiss()
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Stunde eintragen" : "Stunde bearbeiten")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        guard let f = faecher.first else { return }
                        stunde.fach = f
                        stunde.weitereFaecher = faecher.count > 1 ? Array(faecher.dropFirst()) : nil
                        stunde.lehrkraft = stunde.lehrkraft.trimmingCharacters(in: .whitespaces)
                        stunde.raum = stunde.raum.trimmingCharacters(in: .whitespaces)
                        store.speichere(stunde, in: \.klassenStunden)
                        dismiss()
                    }
                    .disabled(faecher.isEmpty)
                }
            }
            .onAppear {
                faecher = Faecher.sortiert(Array(Set(stunde.alleFaecher.filter { !$0.isEmpty })))
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 520)
        #endif
    }
}
