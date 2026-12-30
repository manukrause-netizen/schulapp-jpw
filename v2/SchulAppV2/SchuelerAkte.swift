import SwiftUI
import QuickLook

/// Noten einer Schülerin / eines Schülers, nach Fach gruppiert mit gewichtetem Schnitt (nur Ansicht;
/// eingetragen wird im Modul Noten).
struct NotenAbschnitt: View {
    @EnvironmentObject private var store: SyncStore
    @State private var vorschau: URL?
    @Environment(\.modulOeffnen) private var modulOeffnen
    @Environment(\.dismiss) private var dismiss
    @AppStorage("v2.notenKlasse") private var notenKlasse = ""
    @AppStorage("v2.notenFach") private var notenFach = ""
    @AppStorage("v2.notenTeil") private var notenTeil = "Notenverwaltung"
    let klasse: UUID
    let schueler: UUID

    private var noten: [Note] {
        let geloescht = Set(store.doc.nachweise.filter(\.geloescht).map(\.id))
        return store.doc.noten.aktiv.filter { $0.schueler == schueler && !geloescht.contains($0.nachweis ?? UUID()) }
            .sorted { $0.datum < $1.datum }
    }

    /// Gesamtschnitt: Für jede Gewichtung den Teilschnitt bilden, mit der Gewichtung multiplizieren,
    /// addieren und durch die Summe der vorkommenden Gewichtungen teilen.
    /// Beispiel: Proben Ø 2,5 (2-fach), Mündlich Ø 3,0 (1-fach) → (2,5·2 + 3,0·1) / (2 + 1) = 2,67.
    nonisolated static func schnitt(_ n: [Note], probe: Int) -> Double? {
        let gruppen = Dictionary(grouping: n) { $0.faktor(probe: probe) }.filter { $0.key > 0 }
        guard !gruppen.isEmpty else { return nil }
        var summe = 0.0, gewichte = 0.0
        for (g, noten) in gruppen {
            let teil = Double(noten.reduce(0) { $0 + $1.note }) / Double(noten.count)
            summe += teil * g
            gewichte += g
        }
        return summe / gewichte
    }

    private func oeffnen(_ fach: String) {
        notenKlasse = klasse.uuidString
        notenFach = fach
        notenTeil = "Notenverwaltung"
        dismiss()
        modulOeffnen(.noten)
    }

    var body: some View {
        let alle = noten
        let faecher = Array(Set(alle.map(\.fach))).sorted { (Faecher.alle.firstIndex(of: $0) ?? 99) < (Faecher.alle.firstIndex(of: $1) ?? 99) }
        Section {
            if alle.isEmpty { Text("Noch keine Noten.").foregroundStyle(.secondary) }
            ForEach(faecher, id: \.self) { f in
                let nf = alle.filter { $0.fach == f }
                let probe = store.probenGewicht(klasse: klasse, fach: f)
                DisclosureGroup {
                    ForEach(nf) { n in
                        HStack {
                            Text("\(n.note)").font(.headline.monospacedDigit()).frame(width: 24)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(n.art.rawValue + (n.gewicht.map { " (" + Note.gewichtText($0) + ")" } ?? "") + (n.thema.isEmpty ? "" : " · " + n.thema)).lineLimit(1)
                                Text(n.datum.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year(.twoDigits)))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }
                    Button("Im Notentool öffnen", systemImage: "arrow.up.forward.app") { oeffnen(f) }
                } label: {
                    HStack {
                        Circle().fill(FachFarbe.farbe(f)).frame(width: 10, height: 10)
                        Text(f)
                        Spacer()
                        if let s = Self.schnitt(nf, probe: probe) {
                            Text("Ø " + NotenTabelle.zahl(s)).font(.callout.monospacedDigit().weight(.semibold))
                        }
                    }
                }
            }
            Button("Notenbericht als PDF (mit Verlauf)", systemImage: "chart.xyaxis.line") {
                if let k = store.doc.klassen.first(where: { $0.id == klasse }),
                   let s = k.schueler?.first(where: { $0.id == schueler }) {
                    vorschau = NotenBericht.pdf(store: store, klasse: k, schueler: [s])
                }
            }
            .disabled(alle.isEmpty)
            Button("Noten eintragen im Modul Noten", systemImage: "list.number") { oeffnen(faecher.first ?? "") }
        } header: {
            Text("Noten")
        } footer: {
            Text("Standard: Probe 2- oder 3-fach, Kurzprobe und Mündlich 1-fach, Sonstiges 0,5-fach. Beim Eintragen änderbar.")
        }
        .pdfVorschau($vorschau)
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
                FachPicker(klasse: n.klasse, fach: $n.fach, nurMitNoten: true)
                Picker("Art", selection: $n.art) {
                    ForEach(Note.Art.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.menu)
                .onChange(of: n.art) { _, _ in n.gewicht = nil }
                GewichtPicker(gewicht: $n.gewicht, standard: n.art.gewicht(probe: store.probenGewicht(klasse: n.klasse, fach: n.fach)))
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
                                  arten.count > 1 ? x.art.rawValue : nil, x.fach.isEmpty ? nil : x.fach,
                                  x.nachgereicht.map { "nachgereicht " + $0.formatted(.dateTime.day(.twoDigits).month(.twoDigits)) }]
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
                    if x.art == .hausaufgabe {
                        Button(x.nachgereicht == nil ? "Nachgereicht" : "Doch nicht nachgereicht", systemImage: "checkmark.circle") {
                            var n = x; n.nachgereicht = x.nachgereicht == nil ? Date() : nil; store.speichere(n, in: \.schuelerEintraege)
                        }
                    }
                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(x, in: \.schuelerEintraege) }
                }
            }
            Button(arten == [.hausaufgabe] ? "Heute vergessen eintragen" : "Eintrag hinzufügen", systemImage: "plus.circle") {
                istNeu = true
                bearbeiten = SchuelerEintrag(klasse: klasse, schueler: schueler, art: arten[0], datum: Tag.start(Date()))
            }
        } header: {
            Text(arten == [.hausaufgabe] ? "\(titel) (\(e.filter { $0.nachgereicht == nil }.count))" : titel)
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
                    Toggle("Nachgereicht", isOn: Binding(get: { e.nachgereicht != nil }, set: { e.nachgereicht = $0 ? Date() : nil }))
                }
                if e.art == .hausaufgabe || e.art == .mitarbeit {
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
        case .mitarbeit: return "Plus oder Minus"
        case .sozialverhalten: return "z. B. hilfsbereit, Konflikt in der Pause …"
        case .elterngespraech: return "Wer war da, Thema, Vereinbarungen"
        case .notiz: return "Notiz"
        }
    }
}
