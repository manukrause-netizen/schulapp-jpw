import SwiftUI

// Suchen oder eintragen (⌘K): Ein Satz genügt, z. B. „HA 7a Mathe S. 86 Nr. 2 bis Fr“.
// Vor dem Eintragen zeigt die App immer, was sie verstanden hat. Ist etwas unklar, fragt sie nach und rät nicht.

// MARK: - Satz verstehen

struct Schnelleingabe {
    enum Art: String { case hausaufgabe = "Hausaufgabe", note = "Note", vergessen = "Hausaufgabe vergessen", beobachtung = "Beobachtung", todo = "To-do" }

    struct Kind: Equatable {
        let klasse: Klasse
        let schueler: Schueler
    }

    /// Von Hand gewählte Antworten auf Rückfragen.
    struct Antworten: Equatable {
        var art: Art?
        var fach: String?
        var faellig: Date?
        var kind: UUID?
    }

    var art: Art = .todo
    var klasse: Klasse?
    var kind: Kind?
    var fach: String?
    var text = ""
    var note: Int?
    var notenArt: Note.Art = .muendlich
    var faellig: Date?
    /// Beobachtung oder To-do: Der Satz erlaubt beides.
    var artWaehlbar = false
    /// Nur ein Name ohne weitere Angabe: Das ist eine Suche.
    var nurSuche = false
    // Rückfragen
    var kinder: [Kind] = []
    var faecher: [String] = []
    var frage: String?
    var datumFrage: String?

    var bereit: Bool { frage == nil && datumFrage == nil && !nurSuche && (art == .note || !text.isEmpty) }

    // MARK: Muster

    private static func treffer(_ muster: String, _ s: String, gross: Bool = false) -> [String]? {
        guard let r = try? NSRegularExpression(pattern: muster, options: gross ? [] : [.caseInsensitive]),
              let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: s).map { String(s[$0]) } ?? "" }
    }

    private static func ohne(_ muster: String, _ s: String, gross: Bool = false) -> String {
        guard let r = try? NSRegularExpression(pattern: muster, options: gross ? [] : [.caseInsensitive]),
              let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let b = Range(m.range, in: s) else { return s }
        return s.replacingCharacters(in: b, with: " ").replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private static func wort(_ w: String) -> String {
        "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: w) + "(?![\\p{L}\\p{N}])"
    }

    /// Übliche Kurzformen. Kürzel wie „ES“ nur groß geschrieben, sonst träfe es das Wort „es“.
    private static let fachWoerter: [(String, Bool, String)] = [
        ("mathe(matik)?", false, "Mathematik"), ("deutsch", false, "Deutsch"), ("engl(isch)?", false, "Englisch"),
        ("GPG", true, "Geschichte/Politik/Geographie"), ("(geschichte|politik|geographie|erdkunde)", false, "Geschichte/Politik/Geographie"),
        ("(NT|NuT)", true, "Natur und Technik"), ("natur und technik", false, "Natur und Technik"),
        ("WiB", true, "Wirtschaft und Beruf"), ("wirtschaft und beruf", false, "Wirtschaft und Beruf"),
        ("WiK", true, "Wirtschaft und Kommunikation"), ("ES", true, "Ernährung und Soziales"), ("ernährung und soziales", false, "Ernährung und Soziales"),
        ("TE", true, "Technik"), ("technik", false, "Technik"), ("DaZ", true, "Deutsch als Zweitsprache"),
        ("info(rmatik)?", false, "Informatik"), ("ethik", false, "Ethik"), ("sport", false, "Sport"), ("musik", false, "Musik"), ("kunst", false, "Kunst"),
        ("kath(olische)?\\.?( reli(gion|gionslehre)?)?", false, "Katholische Religionslehre"),
        ("ev(angelische)?\\.? reli(gion|gionslehre)?", false, "Evangelische Religionslehre")
    ]

    private static func fachMuster(_ m: String) -> String { "(?<![\\p{L}\\p{N}])" + m + "(?![\\p{L}\\p{N}])" }

    // MARK: Lesen

    @MainActor static func lesen(_ eingabe: String, store: SyncStore, antworten: Antworten, jetzt: Date = Date()) -> Schnelleingabe? {
        let ganz = eingabe.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ganz.isEmpty else { return nil }
        var rest = ganz
        var e = Schnelleingabe()

        if treffer("^to-?do\\b", rest) != nil {
            e.text = ohne("^to-?do\\b:?", rest)
            return e
        }
        let ha = "(?<!\\p{L})(ha|hausaufgaben?)(?!\\p{L})"
        let istVergessen = treffer(ha, rest) != nil && treffer("(?<!\\p{L})vergessen(?!\\p{L})", rest) != nil
        let istHA = !istVergessen && treffer("^(ha|hausaufgaben?)(?!\\p{L})", rest) != nil
        if istHA { rest = ohne("^(ha|hausaufgaben?)(?!\\p{L}):?", rest) }

        // Klasse: längster Name zuerst („7a“ vor „7“).
        for k in store.klassen.sorted(by: { $0.name.count > $1.name.count }) where !k.name.isEmpty {
            if treffer(wort(k.name), rest) != nil {
                e.klasse = k
                rest = ohne("(?<!\\p{L})(klasse |in der )?" + wort(k.name), rest)
                break
            }
        }
        let laeuft = store.laufendeStunde(jetzt)

        if istHA {
            e.art = .hausaufgabe
            if e.klasse == nil, let s = laeuft ?? store.nochHeute(jetzt).first { e.klasse = store.klasse(s.klasse) }
            if e.klasse == nil, store.klassen.count == 1 { e.klasse = store.klassen.first }
            guard let k = e.klasse else {
                e.frage = "Für welche Klasse? Schreib sie dazu, z. B. „HA \(store.klassen.first?.name ?? "7a") …“."
                e.text = rest
                return e
            }
            e.fachBestimmen(&rest, k, nil, store, antworten, laeuft)
            e.fristBestimmen(&rest, k, store, antworten, jetzt)
            e.text = rest
            return e
        }

        // Kinder: Vor- oder Nachname, bei mehreren nachfragen.
        var kinder: [(Kind, Bool)] = []
        for k in store.klassen where e.klasse == nil || e.klasse?.id == k.id {
            for s in k.schuelerSortiert {
                let v = !s.vorname.isEmpty && treffer(wort(s.vorname), rest) != nil
                let n = !s.nachname.isEmpty && treffer(wort(s.nachname), rest) != nil
                if v || n { kinder.append((Kind(klasse: k, schueler: s), v && n)) }
            }
        }
        if kinder.contains(where: \.1) { kinder = kinder.filter(\.1) }
        guard !kinder.isEmpty else { e.klasse = nil; e.text = ganz; return e }
        var gewaehlt = kinder[0].0
        if kinder.count > 1 {
            e.kinder = kinder.map(\.0)
            guard let g = e.kinder.first(where: { $0.schueler.id == antworten.kind }) else {
                e.frage = "Mehrere Kinder passen. Für wen?"
                e.text = ganz
                return e
            }
            gewaehlt = g
        }
        let s = gewaehlt.schueler, k = gewaehlt.klasse
        e.kind = gewaehlt
        e.klasse = k
        let amAnfang = [s.vorname, s.nachname].contains { !$0.isEmpty && treffer("^" + wort($0), rest) != nil }
        for n in [s.vorname, s.nachname] where !n.isEmpty { rest = ohne(wort(n), rest) }

        if istVergessen {
            e.art = .vergessen
            e.fachBestimmen(&rest, k, s, store, antworten, laeuft)
            for m in [ha, "(?<!\\p{L})vergessen(?!\\p{L})", "(?<!\\p{L})hat(?!\\p{L})"] { rest = ohne(m, rest) }
            e.text = rest.isEmpty ? "Ohne Angabe" : rest
            return e
        }

        // Eine Note nur, wenn außer Name, Fach, Art und einer Ziffer nichts anderes dasteht.
        var kern = rest
        for (m, gross, _) in fachWoerter { kern = ohne(fachMuster(m), kern, gross: gross) }
        for f in Faecher.alle { kern = ohne(wort(f), kern) }
        for m in ["note", "kurzprobe", "probe", "mündlich", "mdl\\.?", "in", "eine", "hat"] { kern = ohne("(?<!\\p{L})\(m)(?!\\p{L})", kern) }
        if let n = Int(kern), (1...6).contains(n), kern.count == 1 {
            e.art = .note
            e.note = n
            e.notenArt = treffer("kurzprobe", rest) != nil ? .kurzprobe : (treffer("(?<!\\p{L})probe", rest) != nil ? .probe : .muendlich)
            e.fachBestimmen(&rest, k, s, store, antworten, laeuft)
            return e
        }
        if kern.contains(where: \.isNumber) && !kern.contains(where: \.isLetter) {
            // Nur eine Zahl, aber keine Note: nicht als Beobachtung „7“ eintragen.
            e.frage = "„\(kern)“ ist keine Note von 1 bis 6. Bitte die Note als eine Ziffer schreiben."
            e.text = ganz
            return e
        }
        if rest.isEmpty { e.nurSuche = true; return e }
        e.artWaehlbar = true
        e.art = antworten.art ?? (amAnfang ? .beobachtung : .todo)
        if e.art == .todo {
            e.text = ganz
        } else {
            e.text = rest.prefix(1).uppercased() + rest.dropFirst()
            e.fach = laeuft.flatMap { l in l.alleKlassen.contains(k.id) ? l.alleFaecher.first(where: s.belegt) : nil }
        }
        return e
    }

    /// Fach aus dem Text, sonst das der laufenden Stunde. Unklares wird erfragt.
    @MainActor private mutating func fachBestimmen(_ rest: inout String, _ k: Klasse, _ s: Schueler?, _ store: SyncStore,
                                                   _ antworten: Antworten, _ laeuft: Unterricht?) {
        let moeglich = store.eigeneFaecher(k).filter { s?.belegt($0) ?? true }
        var gefunden: String?
        for f in Faecher.alle where f != "Technik" && gefunden == nil && Self.treffer(Self.wort(f), rest) != nil {
            gefunden = f
            rest = Self.ohne(Self.wort(f), rest)
        }
        if gefunden == nil {
            for (m, gross, f) in Self.fachWoerter where Self.treffer(Self.fachMuster(m), rest, gross: gross) != nil {
                gefunden = f
                rest = Self.ohne(Self.fachMuster(m), rest, gross: gross)
                break
            }
        }
        if let a = antworten.fach, moeglich.contains(a) { fach = a; return }
        if gefunden == nil, let l = laeuft, l.alleKlassen.contains(k.id) { gefunden = l.alleFaecher.first(where: moeglich.contains) }
        if gefunden == nil, moeglich.count == 1 { gefunden = moeglich.first }
        if let g = gefunden, moeglich.contains(g) { fach = g; return }
        frage = gefunden.map { "\($0) steht für die \(k.name) nicht in deinem Stundenplan. Welches Fach?" } ?? "Welches Fach?"
        faecher = moeglich
    }

    @MainActor private mutating func fristBestimmen(_ rest: inout String, _ k: Klasse, _ store: SyncStore, _ antworten: Antworten, _ jetzt: Date) {
        let heute = Tag.start(jetzt)
        let tage = "(montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|mo|di|mi|do|fr|sa|so)"
        let ende = "(?!\\p{L})\\.?"
        let mitWort = "(?<!\\p{L})(?:bis|zum|auf|für)\\s+(?:(?:zum|nächste[nr]?|kommende[nr]?)\\s+)?" + tage + ende
        let nurNaechste = "(?<!\\p{L})(?:nächste[nr]?|kommende[nr]?)\\s+" + tage + ende
        let morgen = "(?<!\\p{L})(?:(?:bis|zum|auf|für)\\s+)?(übermorgen|morgen)(?!\\p{L})"
        let zahl = "(?<!\\p{L})(?:bis|zum|für|auf)\\s+(?:zum\\s+)?(\\d{1,2})\\.\\s?(\\d{1,2})\\.?(?!\\d)"
        var gelesen: Date?, falsch = false
        let satz = rest
        if let (m, t) = [mitWort, nurNaechste].lazy.compactMap({ m in Self.treffer(m, satz).map { (m, $0) } }).first {
            let kuerzel = String(t[1].lowercased().prefix(2))
            let wd = (["mo", "di", "mi", "do", "fr", "sa", "so"].firstIndex(of: kuerzel) ?? 0) + 1
            gelesen = (1...7).map { Tag.plus(heute, $0) }.first { Tag.wochentag($0) == wd }
            rest = Self.ohne(m, rest)
        } else if let t = Self.treffer(morgen, rest) {
            gelesen = Tag.plus(heute, t[1].lowercased() == "übermorgen" ? 2 : 1)
            rest = Self.ohne(morgen, rest)
        } else if let t = Self.treffer(zahl, rest), let tag = Int(t[1]), let monat = Int(t[2]) {
            let jahr = Tag.cal.component(.year, from: heute), jetztMonat = Tag.cal.component(.month, from: heute)
            // Im Herbst meint „12.1.“ den Januar des nächsten Jahres.
            let d = Tag.cal.date(from: DateComponents(year: monat < 8 && jetztMonat >= 8 ? jahr + 1 : jahr, month: monat, day: tag))
            if let d, Tag.cal.component(.day, from: d) == tag, Tag.cal.component(.month, from: d) == monat { gelesen = d } else { falsch = true }
            rest = Self.ohne(zahl, rest)
        } else if let t = Self.treffer("(?<!\\p{L})bis\\s+\\p{L}\\S*", rest) {
            datumFrage = "„\(t[0])“ ist als Frist nicht klar. Bis wann?"
        }
        if let a = antworten.faellig {
            faellig = Tag.start(a)
            datumFrage = Self.fristFehler(Tag.start(a), heute)
        } else if falsch {
            datumFrage = "Diesen Tag gibt es nicht. Bis wann?"
        } else if let g = gelesen {
            faellig = g
            datumFrage = Self.fristFehler(g, heute)
        } else if datumFrage == nil, let f = fach {
            faellig = store.naechsteStunde(klasse: k.id, fach: f, nach: heute) ?? Schuljahr.naechsterSchultag(nach: heute)
        }
    }

    private static func fristFehler(_ d: Date, _ heute: Date) -> String? {
        if d <= heute { return "Die Frist muss nach heute liegen. Bis wann?" }
        if let f = Schuljahr.ferien(am: d) { return "\(Tag.relativ(d)) liegt in den Ferien (\(f.name)). Bis wann?" }
        return Schuljahr.istSchultag(d) ? nil : "\(Tag.relativ(d)) ist kein Schultag. Bis wann?"
    }

    // MARK: Eintragen

    @MainActor func eintragen(_ store: SyncStore) {
        let heute = Tag.start(Date())
        switch art {
        case .hausaufgabe:
            guard let klasse, let fach, let faellig else { return }
            store.speichere(Hausaufgabe(klasse: klasse.id, fach: fach, text: text, gestellt: heute, faellig: faellig), in: \.hausaufgaben)
        case .note:
            guard let kind, let fach, let note else { return }
            store.speichere(Note(klasse: kind.klasse.id, schueler: kind.schueler.id, fach: fach, art: notenArt, note: note, datum: heute), in: \.noten)
        case .vergessen, .beobachtung:
            guard let kind else { return }
            store.speichere(SchuelerEintrag(klasse: kind.klasse.id, schueler: kind.schueler.id,
                                            art: art == .vergessen ? .hausaufgabe : .arbeitsverhalten, datum: heute, fach: fach ?? "",
                                            text: text == "Ohne Angabe" ? "" : text), in: \.schuelerEintraege)
        case .todo:
            store.speichere(Aufgabe(text: text), in: \.aufgaben)
        }
        store.zeigeHinweis("\(art.rawValue) eingetragen", mitRueckgaengig: true)
    }
}

// MARK: - Blatt

/// Ein Feld für alles: Schüler, Klassen, Hausaufgaben und Funktionen suchen oder etwas eintragen (⌘K).
struct SucheBlatt: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let oeffnen: (RootView.Item) -> Void
    @State private var text = ""
    @State private var antworten = Schnelleingabe.Antworten()
    @State private var akte: Schnelleingabe.Kind?
    @FocusState private var fokus: Bool

    private struct Treffer: Identifiable {
        let id: String
        let titel: String
        let unter: String
        let symbol: String
        /// true: Das Blatt bleibt offen (z. B. weil die Akte darüber erscheint).
        var offen = false
        let aktion: () -> Void
    }

    private var treffer: [Treffer] {
        let q = text.trimmingCharacters(in: .whitespaces)
        func passt(_ s: String) -> Bool { q.isEmpty || s.localizedCaseInsensitiveContains(q) }
        var t: [Treffer] = []
        for item in Ort.allCases.flatMap(\.teile) where passt(item.rawValue) || passt(item.teilName) {
            t.append(.init(id: item.rawValue, titel: item.teilName, unter: "Funktion · \(Ort.von(item)?.rawValue ?? "")", symbol: item.symbol) { oeffnen(item) })
        }
        if passt("Lehrnachweis") {
            t.append(.init(id: "lehrnachweis", titel: "Lehrnachweis", unter: "Funktion · Unterricht", symbol: "doc.richtext") { oeffnen(.unterricht) })
        }
        if passt("Sicherungen und Papierkorb") {
            t.append(.init(id: "sicherungen", titel: "Sicherungen und Papierkorb", unter: "Einstellungen", symbol: "clock.arrow.circlepath") { oeffnen(.einstellungen) })
        }
        guard !q.isEmpty else { return t }
        for k in store.klassen {
            for s in k.schuelerSortiert where passt("\(s.vorname) \(s.nachname)") || passt(s.name) {
                t.append(.init(id: s.id.uuidString, titel: "\(s.vorname) \(s.nachname)", unter: "Schülerakte · \(k.name)", symbol: "person", offen: true) {
                    akte = .init(klasse: k, schueler: s)
                })
            }
            if passt(k.name) || passt("Klasse \(k.name)") {
                t.append(.init(id: k.id.uuidString, titel: "Klasse \(k.name)", unter: k.faecher.joined(separator: " · "), symbol: "person.2") {
                    OrtKlasse.setzen(k.id); oeffnen(.schueler)
                })
            }
        }
        for h in store.doc.hausaufgaben.aktiv.sorted(by: { $0.faellig > $1.faellig }) where passt(h.text) {
            let k = store.klasse(h.klasse)
            t.append(.init(id: h.id.uuidString, titel: h.text, unter: "Hausaufgabe · \(k?.name ?? "") \(h.fach) · \(h.faellig.formatted(.dateTime.day().month()))",
                           symbol: "pencil.and.list.clipboard") {
                if let k { OrtKlasse.setzen(k.id) }
                oeffnen(.hausaufgaben)
            })
        }
        return Array(t.prefix(40))
    }

    private static let beispiele = ["To-do Kopien für Freitag", "HA Mathe S. 86 Nr. 2 bis Fr"]

    var body: some View {
        let eintrag = Schnelleingabe.lesen(text, store: store, antworten: antworten)
        let liste = treffer
        NavigationStack {
            VStack(spacing: 0) {
                TextField("Suchen oder eintragen", text: $text)
                    .textFieldStyle(.plain)
                    .font(.title2)
                    .focused($fokus)
                    .submitLabel(.done)
                    .onSubmit { if let e = eintrag, e.bereit, liste.isEmpty { eintragen(e) } }
                    .padding(.horizontal, 18).frame(minHeight: 56)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.06)))
                    .padding(16)
                List {
                    if text.isEmpty { beispiele }
                    if let e = eintrag, !e.nurSuche, text.count > 2 { Section("Eintragen") { vorschau(e) } }
                    if !liste.isEmpty { Section(text.isEmpty ? "Öffnen" : "Gefunden") { ForEach(liste) { zeile($0) } } }
                }
            }
            .navigationTitle("Suchen oder eintragen")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Schließen") { dismiss() } } }
        }
        .frame(minWidth: 480, minHeight: 560)
        .onAppear { fokus = true }
        // Neuer Text: Antworten auf frühere Rückfragen gelten nicht mehr.
        .onChange(of: text) { antworten = .init() }
        .sheet(isPresented: Binding(get: { akte != nil }, set: { if !$0 { akte = nil } })) {
            if let a = akte { SchuelerUebersicht(klasse: a.klasse.id, schuelerID: a.schueler.id) }
        }
    }

    private var beispiele: some View {
        Section("Zum Beispiel") {
            ForEach(Self.beispiele, id: \.self) { b in
                Button { text = b } label: { Label(b, systemImage: "text.cursor").foregroundStyle(.primary) }.buttonStyle(.plain).frame(minHeight: 36)
            }
        }
    }

    private func zeile(_ e: Treffer) -> some View {
        Button { e.aktion(); if !e.offen { dismiss() } } label: {
            HStack(spacing: 12) {
                Image(systemName: e.symbol).foregroundStyle(Color.accentColor).frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.titel).foregroundStyle(.primary).lineLimit(1)
                    Text(e.unter).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func eintragen(_ e: Schnelleingabe) {
        e.eintragen(store)
        dismiss()
    }

    // MARK: Vorschau

    @ViewBuilder private func vorschau(_ e: Schnelleingabe) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if e.artWaehlbar {
                Picker("Art", selection: Binding(get: { e.art }, set: { antworten.art = $0 })) {
                    Text("Beobachtung").tag(Schnelleingabe.Art.beobachtung)
                    Text("To-do").tag(Schnelleingabe.Art.todo)
                }
                .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 300)
            } else {
                Text(e.art.rawValue).font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentColor)
            }
            VStack(alignment: .leading, spacing: 3) {
                if !wer(e).isEmpty { Text(wer(e)).font(.subheadline).foregroundStyle(.secondary) }
                Text(was(e)).font(.title3.weight(.semibold))
                Text(ziel(e)).font(.subheadline).foregroundStyle(.secondary)
            }
            if let f = e.frage { frage(f) }
            if !e.kinder.isEmpty {
                chips(e.kinder.map { ($0.schueler.id.uuidString, "\($0.schueler.vorname) \($0.schueler.nachname), \($0.klasse.name)", $0.schueler.id == antworten.kind) }) { id in
                    antworten.kind = UUID(uuidString: id)
                }
            }
            if !e.faecher.isEmpty { chips(e.faecher.map { ($0, $0, false) }) { antworten.fach = $0 } }
            if e.art == .hausaufgabe, e.frage == nil { frist(e) }
            Button { eintragen(e) } label: { Text("Eintragen").frame(maxWidth: .infinity, minHeight: 32) }
                .buttonStyle(.borderedProminent)
                .disabled(!e.bereit)
        }
        .padding(.vertical, 6)
    }

    private func frage(_ t: String) -> some View {
        Label(t, systemImage: "questionmark.circle.fill").foregroundStyle(Palette.terrakotta).fontWeight(.semibold)
    }

    private func chips(_ werte: [(id: String, name: String, an: Bool)], _ waehlen: @escaping (String) -> Void) -> some View {
        FlussLayout(abstand: 8) {
            ForEach(werte, id: \.id) { w in
                Button { waehlen(w.id) } label: {
                    Text(w.name).padding(.horizontal, 14).frame(minHeight: 40)
                        .background(Capsule().fill(w.an ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.07)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(w.an ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private func frist(_ e: Schnelleingabe) -> some View {
        if let f = e.datumFrage { frage(f) }
        let morgen = Tag.plus(Date(), 1)
        DatePicker("Fällig", selection: Binding(get: { e.faellig ?? morgen }, set: { antworten.faellig = $0 }), in: morgen..., displayedComponents: .date)
        if let k = e.klasse, let f = e.fach, let n = store.naechsteStunde(klasse: k.id, fach: f, nach: Tag.start(Date())),
           e.faellig.map({ !Tag.gleich($0, n) }) ?? true {
            Button("Nächste Stunde: \(Tag.relativ(n))") { antworten.faellig = n }.buttonStyle(.bordered)
        }
    }

    private func wer(_ e: Schnelleingabe) -> String {
        if e.art == .todo { return "Für dich" }
        if let k = e.kind { return "\(k.schueler.vorname) \(k.schueler.nachname), \(k.klasse.name)" }
        return [e.klasse?.name, e.fach].compactMap { $0 }.joined(separator: " · ")
    }

    private func was(_ e: Schnelleingabe) -> String {
        switch e.art {
        case .note: return "Note \(e.note ?? 0)" + (e.fach.map { " in \($0)" } ?? "")
        default: return e.text.isEmpty ? "Was genau?" : e.text
        }
    }

    private func ziel(_ e: Schnelleingabe) -> String {
        switch e.art {
        case .hausaufgabe: return "Erscheint im Schülerheft"
        case .note: return "\(e.notenArt.rawValue), einzelne Note von heute"
        case .vergessen: return "Kommt heute in die Schülerakte" + (e.fach.map { ", \($0)" } ?? "")
        case .beobachtung: return "Kommt heute in die Schülerakte"
        case .todo: return "Steht auf „Jetzt“ und „Dein Tag“"
        }
    }
}
