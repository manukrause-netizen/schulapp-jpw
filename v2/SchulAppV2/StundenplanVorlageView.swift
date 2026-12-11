import SwiftUI

/// Fester Stundenplan Mo–Fr, Stunden 1–8 als Tabelle (im Modul Unterricht über „Stundenplan festlegen“).
/// Wird einmal angelegt und gilt jede Woche.
struct StundenplanVorlageView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: SyncStore
    @State private var bearbeiten: PlanStunde?
    @State private var zeitenBearbeiten = false

    private func eintrag(_ wd: Int, _ st: Int) -> PlanStunde? {
        store.doc.planStunden.aktiv.first { $0.wochentag == wd && $0.stunde == st }
    }

    var body: some View {
        NavigationStack {
            Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else {
                ScrollView([.vertical, .horizontal]) {
                  VStack(alignment: .leading, spacing: 0) {
                    Text("Dein Stundenplan gilt jede Woche, bis du ihn hier änderst. Einzelne Stunden änderst du in der Wochenansicht, ohne dass sich dieser Plan ändert.")
                        .font(.callout).foregroundStyle(.secondary)
                        .frame(maxWidth: 640, alignment: .leading)
                        .padding([.horizontal, .top])
                    Button { zeitenBearbeiten = true } label: {
                        Label("Stundenzeiten anpassen …", systemImage: "clock")
                    }
                    .buttonStyle(.bordered)
                    .padding([.horizontal, .top])
                    Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                        GridRow {
                            Text("").frame(width: 64)
                            ForEach(0..<5, id: \.self) { i in
                                Text(Tag.wochentage[i]).font(.subheadline.weight(.semibold))
                                    .frame(minWidth: 120, maxWidth: .infinity)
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
                        }
                    }
                    .padding()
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
        }
        #if os(macOS)
        .frame(minWidth: 820, idealWidth: 900, minHeight: 620, idealHeight: 700)
        #endif
    }

    @ViewBuilder private func zelle(_ wd: Int, _ st: Int) -> some View {
        let e = eintrag(wd, st)
        Button {
            bearbeiten = e ?? PlanStunde(wochentag: wd, stunde: st, klasse: store.klassen.first?.id ?? UUID(), fach: "")
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                if let e {
                    Text(store.klassenName(e.klasse)).font(.headline)
                    Text(e.fach).font(.caption).lineLimit(1)
                    if !e.raum.isEmpty { Text(e.raum).font(.caption2).foregroundStyle(.secondary) }
                } else {
                    Image(systemName: "plus").foregroundStyle(.tertiary)
                }
            }
            .frame(minWidth: 120, maxWidth: .infinity, minHeight: 58, alignment: e == nil ? .center : .leading)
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
    @State private var klasse: UUID?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Zeit", value: "\(Tag.wochentage[stunde.wochentag - 1]), \(stunde.stunde + 1). Stunde")
                    KlassePicker(klasse: $klasse)
                    FachPicker(klasse: klasse, fach: $stunde.fach)
                    TextField("Raum (optional)", text: $stunde.raum)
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
                        if let klasse { stunde.klasse = klasse }
                        store.speichere(stunde, in: \.planStunden)
                        dismiss()
                    }
                    .disabled(klasse == nil || stunde.fach.isEmpty)
                }
            }
            .onAppear { klasse = store.klasse(stunde.klasse) == nil ? nil : stunde.klasse }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 320)
        #endif
    }
}

/// Beginn und Ende der Stunden anpassen (gilt auf allen Geräten, liegt in der Sync-Datei).
struct StundenzeitenView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State private var zeiten: [StundenZeit] = []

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

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(zeiten.indices, id: \.self) { i in
                        HStack {
                            Text("\(i + 1). Stunde").frame(width: 90, alignment: .leading)
                            DatePicker("Beginn", selection: binding(i, ende: false), displayedComponents: .hourAndMinute).labelsHidden()
                            Text("–")
                            DatePicker("Ende", selection: binding(i, ende: true), displayedComponents: .hourAndMinute).labelsHidden()
                        }
                    }
                } footer: {
                    Text("Ändert Beginn, ändert sich das Ende mit (gleiche Länge). Die Zeiten gelten auf allen deinen Geräten.")
                }
                Section {
                    Button("Stunde hinzufügen", systemImage: "plus") {
                        let letzte = zeiten.last ?? StundenZeit(beginn: 7 * 60 + 15, ende: 8 * 60)
                        zeiten.append(StundenZeit(beginn: letzte.ende, ende: letzte.ende + 45))
                    }
                    .disabled(zeiten.count >= 12)
                    Button("Letzte Stunde entfernen", systemImage: "minus", role: .destructive) { zeiten.removeLast() }
                        .disabled(zeiten.count <= 1)
                    Button("Standardzeiten wiederherstellen") {
                        zeiten = Schuljahr.standardStunden.map { StundenZeit(beginn: $0.beginn, ende: $0.ende) }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Stundenzeiten")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        let standard = Schuljahr.standardStunden.map { StundenZeit(beginn: $0.beginn, ende: $0.ende) }
                        store.aendern { d in
                            d.einstellungen.stundenzeiten = zeiten == standard ? nil : zeiten
                            d.einstellungen.geaendert = Date()
                        }
                        dismiss()
                    }
                }
            }
            .onAppear { zeiten = Schuljahr.stunden.map { StundenZeit(beginn: $0.beginn, ende: $0.ende) } }
        }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 460, minHeight: 520, idealHeight: 600)
        #endif
    }
}
