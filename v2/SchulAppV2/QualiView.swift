import SwiftUI

/// Bereich „Qualimodus“ im Modul Noten: Gesamtbewertung des qualifizierenden Abschlusses (MSO §§ 23–26).
struct QualiView: View {
    @EnvironmentObject private var store: SyncStore
    @AppStorage("v2.qualiKlasse") private var klasseID = ""
    @State private var auswahl: UUID?

    private var klassen: [Klasse] {
        let alle = store.doc.klassen.aktiv.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let neun = alle.filter { ($0.jahrgang ?? 0) >= 9 }
        return neun.isEmpty ? alle : neun
    }
    private var klasse: Klasse? { klassen.first { $0.id.uuidString == klasseID } ?? klassen.first }

    var body: some View {
        if let k = klasse {
            VStack(spacing: 0) {
                HStack {
                    Picker("Klasse", selection: Binding(get: { k.id.uuidString }, set: { klasseID = $0; auswahl = nil })) {
                        ForEach(klassen) { Text($0.name).tag($0.id.uuidString) }
                    }
                    .dropDown(k.name, titel: "Klasse")
                    Spacer()
                }
                .padding(.horizontal).padding(.vertical, 10)
                Divider()
                ListeMitDetail(schueler: k.schuelerSortiert, auswahl: $auswahl) {
                    List(selection: $auswahl) {
                        ForEach(k.schuelerSortiert) { s in
                            let r = QualiRechner.berechne(store.quali(klasse: k.id, schueler: s.id))
                            HStack {
                                Text("\(s.nachname), \(s.vorname)")
                                Spacer()
                                if let ok = r.ergebnis {
                                    Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(ok ? Palette.salbei : Palette.terrakotta)
                                }
                            }
                            .tag(s.id)
                        }
                    }
                    .listStyle(.sidebar)
                } detail: {
                    Group {
                        if let s = k.schuelerSortiert.first(where: { $0.id == auswahl }) {
                            QualiFormular(klasse: k, schueler: s).id(s.id)
                        } else {
                            ContentUnavailableView("Schüler wählen", systemImage: "graduationcap",
                                                   description: Text("Wähle links eine Schülerin oder einen Schüler."))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                ErklaerLeiste(text: "Qualimodus für die 9. Jahrgangsstufe: Gesamtbewertung nach MSO §§ 23–26. Bestanden mit Gesamtbewertung mindestens 3,0 (Teiler 18).")
            }
        } else {
            ContentUnavailableView("Keine Klassen", systemImage: "person.3",
                                   description: Text("Lege zuerst unter Einstellungen → Klassen eine 9. Klasse an."))
        }
    }
}

extension SyncStore {
    func quali(klasse: UUID, schueler: UUID) -> QualiEintrag {
        let sj = ZeugnisTermine.schuljahr
        return doc.quali.aktiv.first { $0.schueler == schueler && $0.schuljahr == sj }
            ?? QualiEintrag(klasse: klasse, schueler: schueler, schuljahr: sj)
    }
}

struct QualiFormular: View {
    let klasse: Klasse
    let schueler: Schueler
    @EnvironmentObject private var store: SyncStore
    @State private var q: QualiEintrag
    @State private var geladen: QualiEintrag?

    init(klasse: Klasse, schueler: Schueler) {
        self.klasse = klasse
        self.schueler = schueler
        _q = State(initialValue: QualiEintrag(klasse: klasse.id, schueler: schueler.id, schuljahr: ZeugnisTermine.schuljahr))
    }

    var body: some View {
        let r = QualiRechner.berechne(q)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("\(schueler.vorname) \(schueler.nachname)").font(.title2.bold())
                    Spacer()
                    Button { jfnUebernehmen() } label: { Label("Jahresfortgangsnoten übernehmen", systemImage: "arrow.down.doc") }
                        .help("Aus dem Jahreszeugnis bzw. der Notenverwaltung")
                }
                Karte(titel: "Prüfungsfächer", symbol: "pencil.and.list.clipboard") {
                    zeile("Deutsch (195 Min.)", jfn: $q.dJFN, p: $q.dP, zusatz: $q.dM)
                    zeile("Mathematik (120 Min.)", jfn: $q.mJFN, p: $q.mP, zusatz: $q.mM)
                    Divider()
                    Picker("Drittes Fach", selection: $q.drittes) {
                        ForEach(QualiRechner.dritteFaecher, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu).fixedSize()
                    if q.drittes == "Englisch" {
                        HStack {
                            Text("Englisch").frame(maxWidth: .infinity, alignment: .leading)
                            noteWahl("JFN", $q.drJFN)
                            noteWahl("schriftlich", $q.drP)
                            noteWahl("mündlich", $q.drMuendl)
                        }
                    } else {
                        zeile(q.drittes, jfn: $q.drJFN, p: $q.drP, zusatz: nil)
                    }
                    Divider()
                    Picker("Viertes Fach", selection: $q.viertes) {
                        ForEach(QualiRechner.vierteFaecher, id: \.self) { Text(Zeugnis.fachName($0)).tag($0) }
                    }
                    .pickerStyle(.menu).fixedSize()
                    zeile(Zeugnis.fachName(q.viertes), jfn: $q.viJFN, p: $q.viP, zusatz: nil)
                }
                Karte(titel: "Weitere Noten", symbol: "list.number") {
                    HStack { Text("Projektprüfung (Gesamtnote)").frame(maxWidth: .infinity, alignment: .leading); noteWahl("Note", $q.projekt) }
                    HStack { Text("JFN Wirtschaft und Beruf").frame(maxWidth: .infinity, alignment: .leading); noteWahl("JFN", $q.wib) }
                    HStack { Text("JFN berufsorientierendes Wahlpflichtfach").frame(maxWidth: .infinity, alignment: .leading); noteWahl("JFN", $q.wpf) }
                }
                Karte(titel: r.titel, symbol: "function") {
                    ForEach(Array(r.weg.enumerated()), id: \.offset) { _, z in Text(z).font(.callout) }
                    if let ok = r.ergebnis {
                        Label(ok ? "Quali bestanden" : "Quali nicht bestanden", systemImage: ok ? "checkmark.seal.fill" : "xmark.octagon.fill")
                            .foregroundStyle(ok ? Palette.salbei : Palette.terrakotta).font(.headline)
                    }
                    let g = QualiRechner.gesamtnoten(q)
                    if !g.isEmpty {
                        Divider()
                        Text("Gesamtnoten der Prüfungsfächer (JFN und Prüfung gleich gewichtet)").font(.subheadline.bold())
                        ForEach(g, id: \.0) { f, w in
                            LabeledContent(Zeugnis.fachName(f), value: ZeugnisRechner.zahl(w))
                        }
                        Text("Bei nicht bestandenem Quali kommen diese Gesamtnoten ins Jahres- bzw. Abschlusszeugnis, soweit sie nicht schlechter als die JFN sind (MSO § 26 Abs. 2). Englisch mindestens 4: Zeugnis über den Nachweis von Englischkenntnissen (Anlage 30).")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Text("Zusätzliche mündliche Prüfung in Deutsch/Mathematik nur, wenn 3,0 verfehlt wird; schriftlich : mündlich = 2 : 1. Bitte mit dem Prüfungsausschuss gegenprüfen.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding()
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear {
            let g = store.quali(klasse: klasse.id, schueler: schueler.id)
            q = g
            geladen = g
        }
        .onChange(of: q) { _, neu in
            guard geladen != nil, neu != geladen else { return }
            store.speichere(neu, in: \.quali)
            geladen = neu
        }
    }

    private func zeile(_ titel: String, jfn: Binding<Int?>, p: Binding<Int?>, zusatz: Binding<Int?>?) -> some View {
        HStack {
            Text(titel).frame(maxWidth: .infinity, alignment: .leading)
            noteWahl("JFN", jfn)
            noteWahl("Prüfung", p)
            if let zusatz { noteWahl("Zusatz mündl.", zusatz) }
        }
    }

    private func noteWahl(_ titel: String, _ wert: Binding<Int?>) -> some View {
        VStack(spacing: 2) {
            Text(titel).font(.caption2).foregroundStyle(.secondary)
            Picker(titel, selection: wert) {
                Text("–").tag(Int?.none)
                ForEach(1...6, id: \.self) { Text("\($0)").tag(Int?.some($0)) }
            }
            .pickerStyle(.menu).labelsHidden().fixedSize()
        }
    }

    /// JFN aus dem Jahreszeugnis (falls schon angelegt), sonst aus der Notenverwaltung.
    private func jfnUebernehmen() {
        let jz = store.zeugnis(klasse: klasse.id, schueler: schueler.id, art: .jahres)
        func jfn(_ fach: String) -> Int? {
            if let n = Int(jz.noten[fach] ?? "") { return n }
            return Zeugnis.vorschlag(store.zeugnisSchnitt(klasse: klasse, fach: fach, schueler: schueler)).flatMap { Int($0) }
        }
        q.dJFN = jfn("Deutsch") ?? q.dJFN
        q.mJFN = jfn("Mathematik") ?? q.mJFN
        q.drJFN = jfn(q.drittes) ?? q.drJFN
        q.viJFN = jfn(q.viertes) ?? q.viJFN
        q.wib = jfn("Wirtschaft und Beruf") ?? q.wib
        if let wpf = Zeugnis.wahlpflicht.compactMap(jfn).first { q.wpf = wpf }
        if q.projekt == nil { q.projekt = jz.projektNote }
    }
}
