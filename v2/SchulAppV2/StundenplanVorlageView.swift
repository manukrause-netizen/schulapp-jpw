import SwiftUI

/// Fester Stundenplan Mo–Fr, Stunden 1–8 als Tabelle (im Modul Unterricht über „Stundenplan festlegen“).
/// Wird einmal angelegt und gilt jede Woche.
struct StundenplanVorlageView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: SyncStore
    @State private var bearbeiten: PlanStunde?
    @State private var zeitenBearbeiten = false
    @State private var farbenBearbeiten = false
    @State private var pauseBearbeiten: PausenAuswahl?

    private func eintrag(_ wd: Int, _ st: Int) -> PlanStunde? {
        store.doc.planStunden.aktiv.first { $0.wochentag == wd && $0.stunde == st }
    }

    var body: some View {
        NavigationStack {
            Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else {
                ScrollView(.vertical) {
                  VStack(alignment: .leading, spacing: 0) {
                    Text("Dein Stundenplan gilt jede Woche, bis du ihn hier änderst. Einzelne Stunden änderst du in der Wochenansicht, ohne dass sich dieser Plan ändert. Tippe in eine Pause, um deine Pausenaufsicht einzutragen.")
                        .font(.callout).foregroundStyle(.secondary)
                        .frame(maxWidth: 640, alignment: .leading)
                        .padding([.horizontal, .top])
                    HStack {
                        Button { zeitenBearbeiten = true } label: {
                            Label("Stunden und Pausen anpassen …", systemImage: "clock")
                        }
                        Button { farbenBearbeiten = true } label: {
                            Label("Fächerfarben …", systemImage: "paintpalette")
                        }
                    }
                    .buttonStyle(.bordered)
                    .padding([.horizontal, .top])
                    SeitlichVerschiebbar {
                    Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                        GridRow {
                            Text("").frame(width: 64)
                            ForEach(0..<5, id: \.self) { i in
                                Text(Tag.wochentage[i]).font(.subheadline.weight(.semibold))
                                    .frame(minWidth: 90, maxWidth: .infinity)
                            }
                        }
                        ForEach(0..<Schuljahr.stunden.count, id: \.self) { st in
                            GridRow {
                                Button { zeitenBearbeiten = true } label: {
                                    VStack(spacing: 0) {
                                        Text("\(st + 1).").font(.headline)
                                        Text(Schuljahr.zeit(Schuljahr.stunden[st].beginn)).font(.caption2).foregroundStyle(.secondary)
                                    }
                                    .frame(width: 64)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .help("Stundenzeiten anpassen")
                                ForEach(1...5, id: \.self) { wd in
                                    zelle(wd, st)
                                }
                            }
                            ForEach(Array(Schuljahr.pausen(nachStunde: st).enumerated()), id: \.offset) { _, pa in
                                GridRow {
                                    PausenKopf(pause: pa)
                                    ForEach(1...5, id: \.self) { wd in
                                        PausenZelle(aufsichten: store.aufsichten(wochentag: wd, pause: pa.beginn)) {
                                            pauseBearbeiten = PausenAuswahl(pause: pa, wochentag: wd, datum: nil)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding()
                    }
                  }
                }
            }
            }
            .navigationTitle("Stundenplan festlegen")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .sheet(item: $bearbeiten) { s in
                PlanStundeBearbeiten(stunde: s, istNeu: eintrag(s.wochentag, s.stunde) == nil)
            }
            .sheet(isPresented: $zeitenBearbeiten) { StundenzeitenView() }
            .sheet(isPresented: $farbenBearbeiten) { FachFarbenView() }
            .sheet(item: $pauseBearbeiten) { p in AufsichtenBlatt(auswahl: p) }
        }
        #if os(macOS)
        .frame(minWidth: 820, idealWidth: 900, minHeight: 620, idealHeight: 700)
        #else
        .grossesBlatt()
        #endif
    }

    @ViewBuilder private func zelle(_ wd: Int, _ st: Int) -> some View {
        let e = eintrag(wd, st)
        Button {
            bearbeiten = e ?? PlanStunde(wochentag: wd, stunde: st, klasse: UUID(), fach: "")
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                if let e {
                    Text(store.klassenNamen(e.alleKlassen)).font(.headline).lineLimit(1)
                    Text(Faecher.text(e.alleFaecher)).font(.caption).lineLimit(1)
                    if !e.raum.isEmpty { Text(e.raum).font(.caption2).foregroundStyle(.secondary) }
                } else {
                    Image(systemName: "plus").foregroundStyle(.tertiary)
                }
            }
            .frame(minWidth: 90, maxWidth: .infinity, minHeight: 58, alignment: e == nil ? .center : .leading)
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
}

struct PlanStundeBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var stunde: PlanStunde
    let istNeu: Bool
    @State private var klassen: [UUID] = []
    @State private var faecher: [String] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Zeit", value: "\(Tag.wochentage[stunde.wochentag - 1]), \(stunde.stunde + 1). Stunde")
                    KlassenAuswahl(klassen: $klassen)
                    FaecherAuswahl(faecher: $faecher)
                    TextField("Raum (optional)", text: $stunde.raum)
                } footer: {
                    Text("Du kannst mehrere Klassen und mehrere Fächer ankreuzen, z. B. Sport 8a + 9a oder das Wahlpflichtfach ES + TE parallel.")
                }
                if !istNeu {
                    Section {
                        Button("Stunde entfernen", role: .destructive) {
                            store.loesche(stunde, in: \.planStunden)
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
                        guard let k = klassen.first, let f = faecher.first else { return }
                        stunde.klasse = k
                        stunde.weitereKlassen = klassen.count > 1 ? Array(klassen.dropFirst()) : nil
                        stunde.fach = f
                        stunde.weitereFaecher = faecher.count > 1 ? Array(faecher.dropFirst()) : nil
                        store.speichere(stunde, in: \.planStunden)
                        dismiss()
                    }
                    .disabled(klassen.isEmpty || faecher.isEmpty)
                }
            }
            .onAppear {
                // Bestehende Einträge (eine Klasse, ein Fach, ggf. weitere Klassen) übernehmen.
                let gueltig = Set(store.klassen.map(\.id))
                klassen = store.klassen.map(\.id).filter { stunde.alleKlassen.contains($0) && gueltig.contains($0) }
                faecher = Faecher.sortiert(Array(Set(stunde.alleFaecher.filter { !$0.isEmpty })))
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 520)
        #endif
    }
}

/// Beginn und Ende der Stunden anpassen (gilt auf allen Geräten, liegt in der Sync-Datei).
struct StundenzeitenView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State private var zeiten: [StundenZeit] = []
    @State private var pausen: [Pause] = []

    private func datum(_ min: Int) -> Date {
        Tag.cal.date(bySettingHour: min / 60, minute: min % 60, second: 0, of: Date()) ?? Date()
    }
    private func minuten(_ d: Date) -> Int {
        Tag.cal.component(.hour, from: d) * 60 + Tag.cal.component(.minute, from: d)
    }
    private func binding(_ i: Int, ende: Bool) -> Binding<Date> {
        Binding(get: { datum(ende ? zeiten[i].ende : zeiten[i].beginn) },
                set: { d in
                    let m = minuten(d)
                    if ende { zeiten[i].ende = m }
                    else {
                        let dauer = zeiten[i].ende - zeiten[i].beginn
                        zeiten[i].beginn = m
                        zeiten[i].ende = m + max(dauer, 5)
                    }
                })
    }

    private func pausenBinding(_ pa: Binding<Pause>, ende: Bool) -> Binding<Date> {
        Binding(get: { datum(ende ? pa.wrappedValue.ende : pa.wrappedValue.beginn) },
                set: { d in
                    let m = minuten(d)
                    if ende { pa.wrappedValue.ende = m }
                    else {
                        let dauer = pa.wrappedValue.ende - pa.wrappedValue.beginn
                        pa.wrappedValue.beginn = m
                        pa.wrappedValue.ende = m + max(dauer, 5)
                    }
                })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Stunden") {
                    ForEach(zeiten.indices, id: \.self) { i in
                        HStack {
                            Text("\(i + 1). Stunde").frame(width: 90, alignment: .leading)
                            DatePicker("Beginn", selection: binding(i, ende: false), displayedComponents: .hourAndMinute).labelsHidden()
                            Text("–")
                            DatePicker("Ende", selection: binding(i, ende: true), displayedComponents: .hourAndMinute).labelsHidden()
                        }
                    }
                }
                Section {
                    ForEach($pausen) { $pa in
                        HStack {
                            TextField("Name", text: $pa.name).frame(width: 120)
                            DatePicker("Beginn", selection: pausenBinding($pa, ende: false), displayedComponents: .hourAndMinute).labelsHidden()
                            Text("–")
                            DatePicker("Ende", selection: pausenBinding($pa, ende: true), displayedComponents: .hourAndMinute).labelsHidden()
                            Spacer()
                            let pid = pa.id
                            Button(role: .destructive) { pausen.removeAll { $0.id == pid } } label: { Image(systemName: "trash") }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Pause entfernen")
                        }
                    }
                    Button("Pause hinzufügen", systemImage: "plus.circle") {
                        pausen.append(Pause(name: "Pause", beginn: 10 * 60, ende: 10 * 60 + 15))
                    }
                } header: {
                    Text("Pausen")
                } footer: {
                    Text("Ändert sich der Beginn, ändert sich das Ende mit (gleiche Länge). Stunden und Pausen gelten auf allen deinen Geräten.")
                }
                Section {
                    Button("Stunde hinzufügen", systemImage: "plus.circle") {
                        let letzte = zeiten.last ?? StundenZeit(beginn: 7 * 60 + 15, ende: 8 * 60)
                        zeiten.append(StundenZeit(beginn: letzte.ende, ende: letzte.ende + 45))
                    }
                    .disabled(zeiten.count >= 12)
                    Button("Letzte Stunde entfernen", systemImage: "minus", role: .destructive) { zeiten.removeLast() }
                        .disabled(zeiten.count <= 1)
                    Button("Standardzeiten wiederherstellen") {
                        zeiten = Schuljahr.standardStunden.map { StundenZeit(beginn: $0.beginn, ende: $0.ende) }
                        pausen = Schuljahr.standardPausen
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Stunden und Pausen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        let standard = Schuljahr.standardStunden.map { StundenZeit(beginn: $0.beginn, ende: $0.ende) }
                        store.aufsichtenVerschieben(von: Schuljahr.pausen, nach: pausen)
                        store.aendern { d in
                            d.einstellungen.stundenzeiten = zeiten == standard ? nil : zeiten
                            let p = pausen.sorted { $0.beginn < $1.beginn }
                            d.einstellungen.pausen = p == Schuljahr.standardPausen ? nil : p
                            d.einstellungen.geaendert = Date()
                        }
                        dismiss()
                    }
                }
            }
            .onAppear {
                zeiten = Schuljahr.stunden.map { StundenZeit(beginn: $0.beginn, ende: $0.ende) }
                pausen = Schuljahr.pausen
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 520, minHeight: 620, idealHeight: 720)
        #endif
    }
}
