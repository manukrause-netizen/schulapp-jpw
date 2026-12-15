import SwiftUI

/// Fächerwahl einer Schülerin / eines Schülers: Religion/Ethik, Wahlpflichtfach, Kunst/Musik.
struct FaecherWahlAbschnitt: View {
    @Binding var s: Schueler
    let klassenFaecher: [String]

    var body: some View {
        Section {
            ForEach(Faecher.wahlgruppen) { g in
                Picker(g.titel, selection: Binding(get: { s.wahl(g) }, set: { s.setzeWahl(g, $0) })) {
                    Text("Nicht festgelegt").tag(String?.none)
                    ForEach(optionen(g), id: \.self) { Text($0).tag(String?.some($0)) }
                }
                .pickerStyle(.menu)
            }
        } header: {
            Text("Fächer")
        } footer: {
            Text("Notenliste und Zeugnis zeigen bei diesen Fächern nur das gewählte Fach. „Nicht festgelegt“ heißt: alle Fächer der Gruppe.")
        }
    }

    private func optionen(_ g: Faecher.Wahlgruppe) -> [String] {
        var o = Faecher.auswahl(g, klassenFaecher: klassenFaecher)
        if let w = s.wahl(g), !o.contains(w) { o.append(w) }
        return o
    }
}

/// Alle Fächer der Klasse ankreuzen.
struct KlassenFaecherAuswahl: View {
    @EnvironmentObject private var store: SyncStore
    @Binding var klasse: Klasse

    private var gruppen: [(String, [String])] {
        let wahl = Set(Faecher.wahlgruppen.flatMap(\.faecher))
        let grund: Set<String> = ["Heimat- und Sachunterricht", "Werken und Gestalten"]
        let zusatz: Set<String> = ["Förderunterricht", "Wochenplan", "Klassenrat", "Sprechstunde"]
        let pflicht = Faecher.alle.filter { !wahl.contains($0) && !grund.contains($0) && !zusatz.contains($0) }
        return [("Pflichtfächer", pflicht)]
            + Faecher.wahlgruppen.map { ($0.titel, $0.faecher) }
            + [("Weitere", Faecher.alle.filter { zusatz.contains($0) }),
               ("Grundschule", Faecher.alle.filter { grund.contains($0) })]
    }

    var body: some View {
        Form {
            Section {
                Button("Fächer aus Stundenplan und Noten übernehmen", systemImage: "arrow.down.doc") {
                    let neu = store.notenFaecher(klasse: klasse.id).filter { !klasse.faecher.contains($0) }
                    klasse.faecher = Faecher.sortiert(klasse.faecher + neu)
                }
                if !klasse.faecher.isEmpty {
                    Button("Auswahl leeren", systemImage: "xmark.circle", role: .destructive) { klasse.faecher = [] }
                }
            } footer: {
                Text("Diese Fächer stehen im Modul Noten und im Zeugnis für die ganze Klasse zur Auswahl, auch wenn du sie nicht selbst unterrichtest.")
            }
            ForEach(gruppen, id: \.0) { titel, faecher in
                Section(titel) {
                    ForEach(faecher, id: \.self) { f in
                        Toggle(f, isOn: Binding(
                            get: { klasse.faecher.contains(f) },
                            set: { an in
                                klasse.faecher.removeAll { $0 == f }
                                if an { klasse.faecher = Faecher.sortiert(klasse.faecher + [f]) }
                            }))
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Fächer der Klasse")
    }
}

/// Fächerwahl aller Schülerinnen und Schüler einer Klasse auf einen Blick.
struct KlassenFaecherWahlView: View {
    @Binding var klasse: Klasse

    private var gruppen: [Faecher.Wahlgruppe] {
        let k = klasse.faecher
        guard !k.isEmpty else { return Faecher.wahlgruppen }
        return Faecher.wahlgruppen.filter { g in g.faecher.contains { k.contains($0) } }
    }

    private func binding(_ id: UUID) -> Binding<Schueler>? {
        guard let i = klasse.schueler?.firstIndex(where: { $0.id == id }) else { return nil }
        return Binding(get: { klasse.schueler?[i] ?? Schueler(vorname: "", nachname: "") },
                       set: { klasse.schueler?[i] = $0 })
    }

    var body: some View {
        Form {
            if gruppen.isEmpty {
                Text("Die Klasse hat keine Wahlfächer. Wähle zuerst unter „Fächer der Klasse“ z. B. Religion, Ethik, Kunst oder Musik.")
                    .foregroundStyle(.secondary)
            }
            ForEach(gruppen) { g in
                Section {
                    let optionen = Faecher.auswahl(g, klassenFaecher: klasse.faecher)
                    ForEach(klasse.schuelerSortiert) { sch in
                        if let b = binding(sch.id) {
                            HStack {
                                Text(sch.name).frame(maxWidth: .infinity, alignment: .leading)
                                Picker(sch.name, selection: Binding(get: { b.wrappedValue.wahl(g) },
                                                                    set: { b.wrappedValue.setzeWahl(g, $0) })) {
                                    Text("–").tag(String?.none)
                                    ForEach(optionen, id: \.self) { Text(Faecher.kurz($0) == $0 ? $0 : "\($0) (\(Faecher.kurz($0)))").tag(String?.some($0)) }
                                    if let w = sch.wahl(g), !optionen.contains(w) { Text(w).tag(String?.some(w)) }
                                }
                                .pickerStyle(.menu).labelsHidden().fixedSize()
                            }
                        }
                    }
                    if optionen.count > 1 {
                        Menu("Allen zuweisen …") {
                            ForEach(optionen, id: \.self) { f in
                                Button(f) { setzeAlle(g, f, nurLeere: false) }
                            }
                            Section("Nur wo noch nichts gewählt ist") {
                                ForEach(optionen, id: \.self) { f in
                                    Button(f) { setzeAlle(g, f, nurLeere: true) }
                                }
                            }
                        }
                    }
                } header: {
                    Text(g.titel)
                } footer: {
                    Text(zaehlung(g, optionen: Faecher.auswahl(g, klassenFaecher: klasse.faecher)))
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Fächerwahl")
    }

    private func setzeAlle(_ g: Faecher.Wahlgruppe, _ f: String, nurLeere: Bool) {
        guard var l = klasse.schueler else { return }
        for i in l.indices where !nurLeere || l[i].wahl(g) == nil { l[i].setzeWahl(g, f) }
        klasse.schueler = l
    }

    private func zaehlung(_ g: Faecher.Wahlgruppe, optionen: [String]) -> String {
        let l = klasse.schueler ?? []
        var t = optionen.map { f in "\(f): \(l.filter { $0.wahl(g) == f }.count)" }
        let offen = l.filter { $0.wahl(g) == nil }.count
        if offen > 0 { t.append("nicht festgelegt: \(offen)") }
        return t.joined(separator: " · ")
    }
}
