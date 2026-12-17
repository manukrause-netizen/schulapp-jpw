import SwiftUI

// Lernentwicklungsgespräch mit Zuarbeit der Fachlehrkräfte (Wunsch Manu 17.12.2026).
// Rechtsgrundlage: Die Klassenleitung legt Noten, Aussagen zur Lernentwicklung sowie Sozial- und Lern- und
// Arbeitsverhalten im Einvernehmen mit den Lehrkräften der Klasse fest (MSO § 18 Abs. 6); das dokumentierte LEG
// ersetzt in Jgst. 5–7 das Zwischenzeugnis (MSO § 18 Abs. 9).
// Ablauf:
// - Die Fachlehrkraft kreuzt in einer aus ByCS übernommenen Klasse unter Noten → Zeugnis → Lernentwicklungsgespräch
//   die Kompetenzbereiche ihrer Fächer an (fast immer · oft · teilweise · zu wenig), optional mit Kurzbemerkung, und
//   macht Vorschläge für Sozial- und Lern- und Arbeitsverhalten.
// - „LEG-Beitrag senden“ legt eine Datei „LEG <Klasse> <Lehrkraft>.json“ in ihr eigenes ByCS-Drive (Ordner wie die
//   Notenlisten) und gibt sie nur der Klassenleitung frei.
// - Die Klassenleitung ruft die Beiträge ab: Fachkreuze werden übernommen (grau mit Namen markiert), Vorschläge zu
//   Sozial-/Lern- und Arbeitsverhalten erscheinen nebeneinander; das Kreuz setzt die Klassenleitung selbst.
// Es werden nur Einschätzungen und Bemerkungen übertragen, keine Förder-, Gesundheits- oder Adressdaten.

/// Zuarbeit einer Fachlehrkraft für das LEG eines Kindes.
struct LEGZuarbeit: Codable, Equatable, Hashable {
    var lehrkraft: String
    /// ByCS-Konto-ID der Lehrkraft (für die Lieferübersicht).
    var konto: String?
    var faecher: [String]
    var stand: Date
    /// Teilbereich-ID → Stufe („1“ fast immer, „2“ oft, „3“ teilweise, „5a“ zu wenig) für sv.*, lav.*, k.<Fach>.<i>, f.<Fach>.
    var stufen: [String: String]
    /// Fach → Kurzbemerkung für die Klassenleitung.
    var bemerkungen: [String: String]

    /// Stammen beide Beiträge von derselben Lehrkraft?
    func gleicheLehrkraft(_ o: LEGZuarbeit) -> Bool {
        if let a = konto, let b = o.konto { return a == b }
        return lehrkraft == o.lehrkraft
    }

    /// Fächer, zu denen eine Fachlehrkraft für dieses Kind beiträgt (eigene Fächer der Klasse, vom Kind belegt).
    static func faecher(_ k: Klasse, _ s: Schueler) -> [String] {
        Zeugnis.sortiert(k.faecher.filter { s.belegt($0) && !Faecher.ohneNoten.contains($0) && $0 != "Klassenrat" })
    }

    /// Gehört der Teilbereich zu Sozial-/Lern- und Arbeitsverhalten oder zu einem der Fächer?
    static func gehoertDazu(_ tb: String, faecher: [String]) -> Bool {
        if tb.hasPrefix("sv.") || tb.hasPrefix("lav.") { return true }
        return faecher.contains { f in tb == Bausteine.fachID(f) || tb.hasPrefix("k.\(f).") }
    }

    static func istVerhalten(_ tb: String) -> Bool { tb.hasPrefix("sv.") || tb.hasPrefix("lav.") }

    /// Smileys statt Wertungswörtern (Wunsch Manu 17.12.).
    static let smileys = ["😄", "🙂", "😐", "🙁"]
    static let stufenWahl: [(String, String)] = [("1", "😄 fast immer"), ("2", "🙂 oft"), ("3", "😐 teilweise"), ("5a", "🙁 zu wenig")]
    static func stufenName(_ st: String) -> String {
        let i = Bausteine.legendeIndex(st)
        return smileys[i] + " " + Bausteine.legendeStufen[i]
    }
}

/// Datei „LEG <Klasse> <Lehrkraft>.json“ im ByCS-Drive der Fachlehrkraft, nur für die Klassenleitung freigegeben.
struct LEGBeitrag: Codable {
    static let typWert = "SchulApp-JPW-LEG-Beitrag"
    static let praefix = "LEG "

    var typ = LEGBeitrag.typWert
    var version = 1
    /// ID der Klasse bei der Klassenleitung.
    var klasse: UUID
    var klassenName: String
    var schuljahr: String
    var lehrkraft: String
    var stand: String
    /// Schüler-ID → Zuarbeit.
    var schueler: [String: LEGZuarbeit]
    /// Schüler-ID → „Nachname, Vorname“ (falls die IDs nicht übereinstimmen).
    var namen: [String: String]
}

// MARK: - Senden und Empfangen

extension KlassenByCS {
    /// Fachlehrkraft: LEG-Beitrag der Klasse in das eigene ByCS-Drive legen und nur der Klassenleitung freigeben.
    /// Gibt die Zahl der Kinder mit Einschätzung zurück.
    func legBeitragSenden(_ k: Klasse, store: SyncStore) async throws -> Int {
        guard let kl = k.klassenleitungKonto else {
            throw DriveFehler.http(0, "Für \(k.name) ist keine Klassenleitung aus ByCS bekannt.")
        }
        DriveBrowser.shared.ladeStart()
        let ich = try await meinKonto()
        let eigenerName = store.doc.einstellungen.schuelerApp?.name ?? ""
        let name = eigenerName.isEmpty ? ich.name : eigenerName
        let sj = ZeugnisTermine.schuljahr
        var eintraege: [String: LEGZuarbeit] = [:]
        for s in k.schuelerSortiert {
            guard let e = store.doc.zeugnisse.aktiv.first(where: { $0.schueler == s.id && $0.art == .leg && $0.schuljahr == sj }) else { continue }
            let f = LEGZuarbeit.faecher(k, s)
            let stufen = e.stufen.filter { LEGZuarbeit.gehoertDazu($0.key, faecher: f) }
            var bem: [String: String] = [:]
            for x in f {
                let t = (e.texte[Bausteine.fachID(x)] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { bem[x] = t }
            }
            if stufen.isEmpty && bem.isEmpty { continue }
            eintraege[s.id.uuidString] = LEGZuarbeit(lehrkraft: name, konto: ich.id, faecher: f, stand: e.geaendert,
                                                     stufen: stufen, bemerkungen: bem)
        }
        guard !eintraege.isEmpty else {
            throw DriveFehler.http(0, "Es gibt noch keine Einschätzungen für \(k.name).")
        }
        let beitrag = LEGBeitrag(klasse: k.byCSID, klassenName: k.name, schuljahr: sj, lehrkraft: name,
                                 stand: ISO8601DateFormatter().string(from: Date()), schueler: eintraege,
                                 namen: Dictionary(uniqueKeysWithValues: k.schuelerSortiert.map { ($0.id.uuidString, $0.name) }))
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        let daten = try enc.encode(beitrag)
        let persoenlich = try await DriveAPI.persoenlich()
        try await DriveAPI.ordnerAnlegen(persoenlich, Notenliste.ordner)
        let datei = "\(Notenliste.ordner)/\(LEGBeitrag.praefix)\(Austeilen.sauber(k.name)) \(Austeilen.sauber(name)).json"
        let (_, h) = try await DriveAPI.anfrage(DriveAPI.url(persoenlich, datei), methode: "PUT",
                                                header: ["Content-Type": "application/json"], body: daten)
        guard let fileID = h.value(forHTTPHeaderField: "OC-FileId") else {
            throw DriveFehler.http(0, "Datei gespeichert, aber ohne Kennung – Freigabe nicht möglich.")
        }
        try await DriveAPI.dateiFreigebenLesend(drive: persoenlich.id, item: fileID, nutzer: kl)
        return eintraege.count
    }

    /// Klassenleitung: LEG-Beitrag übernehmen. Fachkreuze werden gesetzt, solange die Klassenleitung sie nicht selbst
    /// geändert hat; Vorschläge zum Verhalten bleiben Vorschläge. true bei Änderungen.
    func legImportieren(_ b: LEGBeitrag, in k: Klasse, store: SyncStore) -> Bool {
        guard b.schuljahr == ZeugnisTermine.schuljahr else { return false }
        let kinder = k.schueler ?? []
        var aenderung = false
        for (sid, z) in b.schueler {
            let id = UUID(uuidString: sid)
            let kind = kinder.first { $0.id == id } ?? b.namen[sid].flatMap { n in kinder.first { $0.name == n } }
            guard let s = kind else { continue }
            var e = store.zeugnis(klasse: k.id, schueler: s.id, art: .leg)
            var liste = e.beitraege ?? []
            if liste.contains(z) { continue }
            liste.removeAll { $0.gleicheLehrkraft(z) }
            liste.append(z)
            e.beitraege = liste
            var h = e.herkunft ?? [:]
            for (tb, st) in z.stufen where !LEGZuarbeit.istVerhalten(tb) {
                if e.stufen[tb] == nil || h[tb] == z.lehrkraft {
                    e.stufen[tb] = st
                    h[tb] = z.lehrkraft
                    if var w = e.wahl { w[tb] = nil; e.wahl = w.isEmpty ? nil : w }
                }
            }
            e.herkunft = h.isEmpty ? nil : h
            e.geaendert = Date()
            store.speichere(e, in: \.zeugnisse)
            aenderung = true
        }
        return aenderung
    }
}

// MARK: - Zuarbeit der Fachlehrkraft

/// Vier Stufen zum Antippen (fast immer · oft · teilweise · zu wenig).
struct LEGStufenWahl: View {
    let titel: String
    @Binding var auswahl: String?

    var body: some View {
        HStack(spacing: 10) {
            Text(titel).font(.callout.weight(.medium))
                .frame(width: 190, alignment: .leading)
            ForEach(LEGZuarbeit.stufenWahl, id: \.0) { st, name in
                let an = auswahl.map { Bausteine.legendeIndex($0) == Bausteine.legendeIndex(st) } ?? false
                Button { auswahl = an ? nil : st } label: {
                    Text(name).font(.callout)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(RoundedRectangle(cornerRadius: 8).fill(an ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.1)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(an ? Color.accentColor : .clear, lineWidth: 1.5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(an ? .isSelected : [])
            }
        }
    }
}

/// Formular der Fachlehrkraft: Einschätzung je Kind für das LEG (wird als Beitrag an die Klassenleitung gesendet).
struct LEGZuarbeitFormular: View {
    let klasse: Klasse
    let schueler: Schueler
    @EnvironmentObject private var store: SyncStore
    @State private var e: ZeugnisEintrag
    @State private var geladen: ZeugnisEintrag?
    @State private var speichern: Task<Void, Never>?

    init(klasse: Klasse, schueler: Schueler) {
        self.klasse = klasse
        self.schueler = schueler
        _e = State(initialValue: ZeugnisEintrag(klasse: klasse.id, schueler: schueler.id, schuljahr: ZeugnisTermine.schuljahr, art: .leg))
    }

    private var faecher: [String] { LEGZuarbeit.faecher(klasse, schueler) }

    private func stufe(_ tb: String) -> Binding<String?> {
        Binding(get: { e.stufen[tb] }, set: { e.stufen[tb] = $0 })
    }

    private func bemerkung(_ f: String) -> Binding<String> {
        Binding(get: { e.texte[Bausteine.fachID(f)] ?? "" },
                set: { e.texte[Bausteine.fachID(f)] = $0.isEmpty ? nil : $0 })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(schueler.vorname) \(schueler.nachname)").font(.title2.bold())
                    Text("Lernentwicklungsgespräch · Zuarbeit für \(klasse.klassenleitungName ?? "die Klassenleitung")")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Karte(titel: "Meine Fächer", symbol: "books.vertical") {
                    if faecher.isEmpty {
                        Text("Für dich sind in dieser Klasse keine Fächer eingetragen.").foregroundStyle(.secondary)
                    }
                    ForEach(faecher, id: \.self) { f in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(Zeugnis.fachName(f)).font(.headline)
                            if let ks = Bausteine.kompetenzen[f] {
                                ForEach(Array(ks.enumerated()), id: \.offset) { i, name in
                                    LEGStufenWahl(titel: name, auswahl: stufe(Bausteine.kompetenzID(f, i)))
                                }
                            } else {
                                LEGStufenWahl(titel: "Einschätzung", auswahl: stufe(Bausteine.fachID(f)))
                            }
                            TextField("Kurze Bemerkung für die Klassenleitung (optional)", text: bemerkung(f), axis: .vertical)
                                .lineLimit(1...6).textFieldStyle(.roundedBorder)
                            Divider()
                        }
                    }
                }
                Karte(titel: "Vorschlag Sozialverhalten", symbol: "person.2") {
                    ForEach(Bausteine.sozial) { t in LEGStufenWahl(titel: t.name, auswahl: stufe(t.id)) }
                }
                Karte(titel: "Vorschlag Lern- und Arbeitsverhalten", symbol: "brain.head.profile") {
                    ForEach(Bausteine.lernArbeit) { t in LEGStufenWahl(titel: t.name, auswahl: stufe(t.id)) }
                }
                Text("Die Klassenleitung entscheidet im Einvernehmen mit den Lehrkräften der Klasse (MSO § 18 Abs. 6). Gesendet werden nur diese Einschätzungen und Bemerkungen, keine Förder- oder Gesundheitsdaten.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear {
            let g = store.zeugnis(klasse: klasse.id, schueler: schueler.id, art: .leg)
            e = g
            geladen = g
        }
        .onChange(of: e) { _, neu in
            guard geladen != nil, neu != geladen else { return }
            speichern?.cancel()
            speichern = Task {
                try? await Task.sleep(nanoseconds: 700_000_000)
                guard !Task.isCancelled else { return }
                store.speichere(neu, in: \.zeugnisse)
            }
        }
        .onDisappear {
            speichern?.cancel()
            if let g = geladen, e != g { store.speichere(e, in: \.zeugnisse) }
        }
    }
}

// MARK: - Lieferübersicht für die Klassenleitung

struct LEGBeitraegeUebersicht: View {
    let klasse: Klasse
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss

    private struct Zeile: Identifiable {
        let id: String
        let name: String
        let faecher: [String]
        let stand: Date?
        let kinder: Int
    }

    private var zeilen: [Zeile] {
        let sj = ZeugnisTermine.schuljahr
        let ids = Set(klasse.schuelerSortiert.map(\.id))
        let alle = store.doc.zeugnisse.aktiv
            .filter { $0.art == .leg && $0.schuljahr == sj && ids.contains($0.schueler) }
            .flatMap { $0.beitraege ?? [] }
        var z: [Zeile] = []
        for lk in klasse.lehrkraefte ?? [] {
            let von = alle.filter { $0.konto == lk.id || $0.lehrkraft == lk.name }
            z.append(Zeile(id: lk.id, name: lk.name, faecher: lk.faecher, stand: von.map(\.stand).max(), kinder: von.count))
        }
        // Beiträge von Lehrkräften, die (noch) nicht in der Klasse eingetragen sind.
        let bekannt = Set((klasse.lehrkraefte ?? []).flatMap { [$0.id, $0.name] })
        let fremde = Dictionary(grouping: alle.filter { !bekannt.contains($0.konto ?? "") && !bekannt.contains($0.lehrkraft) }, by: \.lehrkraft)
        for (name, b) in fremde.sorted(by: { $0.key < $1.key }) {
            z.append(Zeile(id: name, name: name, faecher: Array(Set(b.flatMap(\.faecher))).sorted(), stand: b.map(\.stand).max(), kinder: b.count))
        }
        return z
    }

    private var fehlende: [Zeile] { zeilen.filter { $0.stand == nil } }

    var body: some View {
        NavigationStack {
            List {
                if zeilen.isEmpty {
                    Text("In dieser Klasse sind noch keine Lehrkräfte über ByCS eingeladen.").foregroundStyle(.secondary)
                }
                ForEach(zeilen) { z in
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(z.name)
                            Text(z.faecher.map(Zeugnis.fachName).joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if let st = z.stand {
                            Label("\(z.kinder) Kinder · \(st.formatted(.dateTime.day(.twoDigits).month(.twoDigits)))", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(Palette.salbei).font(.callout)
                        } else {
                            Label("fehlt", systemImage: "clock").foregroundStyle(Palette.kupfer).font(.callout)
                        }
                    }
                }
                if !fehlende.isEmpty {
                    Section {
                        Button("Erinnerung kopieren", systemImage: "doc.on.doc") {
                            Zwischenablage.kopiere(erinnerung)
                        }
                    } footer: {
                        Text("Kopiert eine kurze Erinnerung, z. B. für eine Dienstmail an \(fehlende.map(\.name).joined(separator: ", ")).")
                    }
                }
            }
            .navigationTitle("LEG-Beiträge \(klasse.name)")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .frame(minWidth: 420, minHeight: 420)
    }

    private var erinnerung: String {
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year()
        return "Liebe Kolleginnen und Kollegen,\n\nfür die Lernentwicklungsgespräche der Klasse \(klasse.name) fehlen mir noch eure Einschätzungen. "
            + "Bitte in der App unter Noten → Zeugnis → Lernentwicklungsgespräch ankreuzen und „LEG-Beitrag an Klassenleitung senden“ wählen. "
            + "Die Gespräche finden bis zum \(store.zeugnisDatum(.leg).formatted(df)) statt.\n\nVielen Dank!"
    }
}
