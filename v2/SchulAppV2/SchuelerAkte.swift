import SwiftUI

/// Noten einer Schülerin / eines Schülers, nach Fach gruppiert mit gewichtetem Schnitt.
struct NotenAbschnitt: View {
    @EnvironmentObject private var store: SyncStore
    let klasse: UUID
    let schueler: UUID
    @State private var bearbeiten: Note?
    @State private var istNeu = false

    private var noten: [Note] {
        store.doc.noten.aktiv.filter { $0.schueler == schueler }.sorted { $0.datum < $1.datum }
    }
    private var probe: Int { store.doc.einstellungen.probenGewicht ?? 2 }

    static func schnitt(_ n: [Note], probe: Int) -> Double? {
        let w = n.reduce(0.0) { $0 + $1.art.gewicht(probe: probe) }
        guard w > 0 else { return nil }
        return n.reduce(0.0) { $0 + Double($1.note) * $1.art.gewicht(probe: probe) } / w
    }

    var body: some View {
        let alle = noten
        let faecher = Array(Set(alle.map(\.fach))).sorted { (Faecher.alle.firstIndex(of: $0) ?? 99) < (Faecher.alle.firstIndex(of: $1) ?? 99) }
        Section {
            if alle.isEmpty { Text("Noch keine Noten.").foregroundStyle(.secondary) }
            ForEach(faecher, id: \.self) { f in
                let nf = alle.filter { $0.fach == f }
                DisclosureGroup {
                    ForEach(nf) { n in
                        Button { istNeu = false; bearbeiten = n } label: {
                            HStack {
                                Text("\(n.note)").font(.headline.monospacedDigit()).frame(width: 24)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(n.art.rawValue + (n.thema.isEmpty ? "" : " · " + n.thema)).lineLimit(1)
                                    Text(n.datum.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year(.twoDigits)))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(n, in: \.noten) }
                        }
                    }
                } label: {
                    HStack {
                        Circle().fill(FachFarbe.farbe(f)).frame(width: 10, height: 10)
                        Text(f)
                        Spacer()
                        if let s = Self.schnitt(nf, probe: probe) {
                            Text("Ø " + s.formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: "de_DE"))))
                                .font(.callout.monospacedDigit().weight(.semibold))
                        }
                    }
                }
            }
            Button("Note eintragen", systemImage: "plus") {
                istNeu = true
                bearbeiten = Note(klasse: klasse, schueler: schueler, fach: "", art: .probe, note: 3, datum: Tag.start(Date()))
            }
        } header: {
            HStack {
                Text("Noten")
                Spacer()
                Picker("Probe zählt", selection: Binding(
                    get: { probe },
                    set: { g in store.aendern { d in d.einstellungen.probenGewicht = g; d.einstellungen.geaendert = Date() } })) {
                    Text("Probe 2-fach").tag(2)
                    Text("Probe 3-fach").tag(3)
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()
            }
        } footer: {
            Text("Gewichtung: Probe \(probe)-fach, Kurzprobe und Mündlich 1-fach, Sonstiges 0,5-fach.")
        }
        .sheet(item: $bearbeiten) { n in NoteBearbeiten(n: n, istNeu: istNeu) }
    }
}

struct NoteBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var n: Note
    let istNeu: Bool

    var body: some View {
        NavigationStack {
            Form {
                FachPicker(klasse: n.klasse, fach: $n.fach)
                Picker("Art", selection: $n.art) {
                    ForEach(Note.Art.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.menu)
                Picker("Note", selection: $n.note) {
                    ForEach(1...6, id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
                DatePicker("Datum", selection: $n.datum, displayedComponents: .date)
                TextField("Thema (optional)", text: $n.thema)
                if !istNeu {
                    Button("Note löschen", role: .destructive) { store.loesche(n, in: \.noten); dismiss() }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Neue Note" : "Note")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { n.datum = Tag.start(n.datum); store.speichere(n, in: \.noten); dismiss() }
                        .disabled(n.fach.isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 360)
        #endif
    }
}

/// Einträge einer Art (z. B. Beobachtungen oder vergessene Hausaufgaben).
struct EintraegeAbschnitt: View {
    @EnvironmentObject private var store: SyncStore
    let titel: String
    let arten: [SchuelerEintrag.Art]
    let klasse: UUID
    let schueler: UUID
    @State private var bearbeiten: SchuelerEintrag?
    @State private var istNeu = false

    private var eintraege: [SchuelerEintrag] {
        store.doc.schuelerEintraege.aktiv.filter { $0.schueler == schueler && arten.contains($0.art) }
            .sorted { $0.datum > $1.datum }
    }

    var body: some View {
        let e = eintraege
        Section {
            if e.isEmpty { Text("Keine Einträge.").foregroundStyle(.secondary) }
            ForEach(e) { x in
                Button { istNeu = false; bearbeiten = x } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: x.art.symbol).foregroundStyle(.secondary).frame(width: 20)
                        VStack(alignment: .leading, spacing: 1) {
                            Text([x.datum.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year(.twoDigits)),
                                  arten.count > 1 ? x.art.rawValue : nil, x.fach.isEmpty ? nil : x.fach]
                                    .compactMap { $0 }.joined(separator: " · "))
                                .font(.caption).foregroundStyle(.secondary)
                            if !x.text.isEmpty { Text(x.text).lineLimit(4) }
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(x, in: \.schuelerEintraege) }
                }
            }
            Button(arten == [.hausaufgabe] ? "Heute vergessen eintragen" : "Eintrag hinzufügen", systemImage: "plus") {
                istNeu = true
                bearbeiten = SchuelerEintrag(klasse: klasse, schueler: schueler, art: arten[0], datum: Tag.start(Date()))
            }
        } header: {
            Text(arten == [.hausaufgabe] ? "\(titel) (\(e.count))" : titel)
        }
        .sheet(item: $bearbeiten) { x in EintragBearbeiten(e: x, arten: arten, istNeu: istNeu) }
    }
}

struct EintragBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var e: SchuelerEintrag
    let arten: [SchuelerEintrag.Art]
    let istNeu: Bool

    var body: some View {
        NavigationStack {
            Form {
                if arten.count > 1 {
                    Picker("Art", selection: $e.art) {
                        ForEach(arten, id: \.self) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                    }
                    .pickerStyle(.menu)
                }
                DatePicker("Datum", selection: $e.datum, displayedComponents: .date)
                if e.art == .hausaufgabe {
                    Picker("Fach", selection: $e.fach) {
                        Text("Ohne Fach").tag("")
                        ForEach(Faecher.alle, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu)
                }
                Section(e.art == .hausaufgabe ? "Bemerkung (optional)" : "Text") {
                    TextField(platzhalter, text: $e.text, axis: .vertical).lineLimit(3...10).labelsHidden()
                }
                if !istNeu {
                    Button("Eintrag löschen", role: .destructive) { store.loesche(e, in: \.schuelerEintraege); dismiss() }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(e.art.rawValue)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { e.datum = Tag.start(e.datum); store.speichere(e, in: \.schuelerEintraege); dismiss() }
                        .disabled(e.art != .hausaufgabe && e.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 380)
        #endif
    }

    private var platzhalter: String {
        switch e.art {
        case .hausaufgabe: return "z. B. Heft vergessen"
        case .arbeitsverhalten: return "z. B. arbeitet konzentriert, braucht viele Hilfen …"
        case .sozialverhalten: return "z. B. hilfsbereit, Konflikt in der Pause …"
        case .elterngespraech: return "Wer war da, Thema, Vereinbarungen"
        case .notiz: return "Notiz"
        }
    }
}
