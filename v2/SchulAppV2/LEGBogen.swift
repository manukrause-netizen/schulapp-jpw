import SwiftUI

// LEG-Bögen nach dem Vorbild der ISB-Dokumentationsbögen (Du-Sätze je Kompetenz, vier Spalten), angepasst an die
// Teilbereiche des Zeugnismoduls und den LehrplanPLUS Mittelschule (Wunsch Manu 17.12.2026):
// - Selbsteinschätzungsbogen: Schüler kreuzen vor dem Gespräch je Ich-Satz einen Smiley an.
// - Rückmeldebogen: Einschätzung der Lehrkraft (aus dem LEG-Tool) als Du-Sätze mit markiertem Smiley, geht an das Kind.
// - Wertungen erscheinen als Smileys (lachend = fast immer, lächelnd = oft, neutral = teilweise, traurig = zu wenig).
// - Jeder Bogen hat 4 A4-Seiten = ein DIN-A3-Blatt, mittig gefaltet (Druck über A3Bogen.falten).

enum LEGSaetze {
    /// Teilbereich-ID → (Du-Satz, Ich-Satz).
    static let verhalten: [String: (du: String, ich: String)] = [
        "sv.verantwortung": ("Du hältst dich an Regeln und Vereinbarungen und übernimmst Verantwortung.",
                             "Ich halte mich an Regeln und Vereinbarungen und übernehme Verantwortung."),
        "sv.kooperation": ("Du arbeitest mit anderen gut zusammen und bringst dich in die Gruppenarbeit ein.",
                           "Ich arbeite mit anderen gut zusammen und bringe mich in die Gruppenarbeit ein."),
        "sv.kommunikation": ("Du hörst anderen zu, lässt sie ausreden und gehst freundlich mit ihnen um.",
                             "Ich höre anderen zu, lasse sie ausreden und gehe freundlich mit ihnen um."),
        "sv.konflikt": ("Du bleibst bei Streit ruhig und löst Konflikte im Gespräch.",
                        "Ich bleibe bei Streit ruhig und löse Konflikte im Gespräch."),
        "lav.interesse": ("Du verfolgst den Unterricht aufmerksam und meldest dich regelmäßig.",
                          "Ich verfolge den Unterricht aufmerksam und melde mich regelmäßig."),
        "lav.konzentration": ("Du arbeitest konzentriert und bleibst auch bei schwierigen Aufgaben dran.",
                              "Ich arbeite konzentriert und bleibe auch bei schwierigen Aufgaben dran."),
        "lav.organisation": ("Du hast dein Material dabei, erledigst deine Hausaufgaben und führst deine Hefte ordentlich.",
                             "Ich habe mein Material dabei, erledige meine Hausaufgaben und führe meine Hefte ordentlich."),
        "lav.reflexion": ("Du weißt, was du schon gut kannst, und überlegst, wie du besser lernen kannst.",
                          "Ich weiß, was ich schon gut kann, und überlege, wie ich besser lernen kann.")
    ]

    /// „Fach|Kompetenzbereich“ oder „Kompetenzbereich“ → (Du-Satz, Ich-Satz).
    static let kompetenz: [String: (du: String, ich: String)] = [
        "Sprechen und Zuhören": ("Du hörst aufmerksam zu und sprichst verständlich und zusammenhängend vor anderen.",
                                 "Ich höre aufmerksam zu und spreche verständlich und zusammenhängend vor anderen."),
        "Lesen – mit Texten und weiteren Medien umgehen": ("Du liest Texte flüssig, verstehst sie und entnimmst ihnen wichtige Informationen.",
                                                           "Ich lese Texte flüssig, verstehe sie und entnehme ihnen wichtige Informationen."),
        "Schreiben": ("Du schreibst Texte passend zur Aufgabe, gut gegliedert und gut lesbar.",
                      "Ich schreibe Texte passend zur Aufgabe, gut gegliedert und gut lesbar."),
        "Sprachgebrauch": ("Du wendest Grammatik- und Rechtschreibregeln richtig an.",
                           "Ich wende Grammatik- und Rechtschreibregeln richtig an."),
        "Zahlen und Operationen": ("Du rechnest sicher im Kopf und schriftlich und erklärst deine Rechenwege.",
                                   "Ich rechne sicher im Kopf und schriftlich und erkläre meine Rechenwege."),
        "Sachaufgaben": ("Du findest in Sachaufgaben die wichtigen Angaben und planst einen Lösungsweg.",
                         "Ich finde in Sachaufgaben die wichtigen Angaben und plane einen Lösungsweg."),
        "Größen und Messen": ("Du rechnest mit Größen und Einheiten und schätzt sinnvoll.",
                              "Ich rechne mit Größen und Einheiten und schätze sinnvoll."),
        "Raum und Form": ("Du erkennst Figuren und Körper, zeichnest genau und berechnest sie.",
                          "Ich erkenne Figuren und Körper, zeichne genau und berechne sie."),
        "Funktionaler Zusammenhang": ("Du erkennst Zusammenhänge zwischen Größen, z. B. beim Dreisatz und bei Prozenten.",
                                      "Ich erkenne Zusammenhänge zwischen Größen, z. B. beim Dreisatz und bei Prozenten."),
        "Daten und Zufall": ("Du liest Tabellen und Diagramme und stellst Daten selbst dar.",
                             "Ich lese Tabellen und Diagramme und stelle Daten selbst dar."),
        "Englisch|Wortschatz und dessen Anwendung in Sprache und Schrift": ("Du kennst die gelernten Wörter und wendest sie richtig an.",
                                                                            "Ich kenne die gelernten Wörter und wende sie richtig an."),
        "Englisch|Aussprache und Intonation": ("Du sprichst englische Wörter und Sätze verständlich aus.",
                                               "Ich spreche englische Wörter und Sätze verständlich aus."),
        "Englisch|Grammatik": ("Du wendest die gelernten Grammatikregeln richtig an.",
                               "Ich wende die gelernten Grammatikregeln richtig an."),
        "Englisch|Hörverstehen": ("Du verstehst englische Hörtexte und Arbeitsanweisungen.",
                                  "Ich verstehe englische Hörtexte und Arbeitsanweisungen."),
        "Englisch|Schreiben": ("Du schreibst kurze englische Texte verständlich und mit dem gelernten Wortschatz.",
                               "Ich schreibe kurze englische Texte verständlich und mit dem gelernten Wortschatz.")
    ]

    static func satz(fach f: String, kompetenz k: String?, ich: Bool) -> String {
        if let k, let s = kompetenz["\(f)|\(k)"] ?? kompetenz[k] { return ich ? s.ich : s.du }
        let n = Zeugnis.fachName(f)
        return ich ? "Ich arbeite in \(n) aktiv mit und zeige, was ich gelernt habe."
                   : "Du arbeitest in \(n) aktiv mit und zeigst, was du gelernt hast."
    }

    /// Standardliste: ein Satz je Teilbereich und je Kompetenzbereich (Deutsch, Mathematik, Englisch, DaZ).
    static var standard: [LEGSatz] {
        var l: [LEGSatz] = []
        for t in Bausteine.sozial + Bausteine.lernArbeit {
            if let sa = verhalten[t.id] { l.append(LEGSatz(bezug: t.id, ich: sa.ich, du: sa.du)) }
        }
        for f in ["Deutsch", "Mathematik", "Englisch", "Deutsch als Zweitsprache"] {
            for (i, k) in (Bausteine.kompetenzen[f] ?? []).enumerated() {
                l.append(LEGSatz(bezug: Bausteine.kompetenzID(f, i),
                                 ich: satz(fach: f, kompetenz: k, ich: true), du: satz(fach: f, kompetenz: k, ich: false)))
            }
        }
        return l
    }
}

/// Ein Satz des Selbsteinschätzungsbogens (Ich-Form) mit seiner Entsprechung im Rückmeldebogen (Du-Form).
/// `bezug` verbindet ihn mit der Einschätzung im LEG-Tool: Teilbereich (sv.*, lav.*), Kompetenzbereich (k.<Fach>.<i>)
/// oder Fach (f.<Fach>). Mehrere Sätze dürfen denselben Bezug haben.
struct LEGSatz: Codable, Equatable, Hashable, Identifiable {
    var id = UUID()
    var bezug: String
    var ich: String
    var du: String
    var aktiv = true

    /// Bereich des Bogens: „sv“, „lav“ oder der Fachname.
    var bereich: String { Self.bereich(bezug) }

    static func bereich(_ bezug: String) -> String {
        if bezug.hasPrefix("sv.") { return "sv" }
        if bezug.hasPrefix("lav.") { return "lav" }
        if bezug.hasPrefix("f.") { return String(bezug.dropFirst(2)) }
        if bezug.hasPrefix("k."), let punkt = bezug.lastIndex(of: ".") {
            return String(bezug[bezug.index(bezug.startIndex, offsetBy: 2)..<punkt])
        }
        return bezug
    }

    static func bereichTitel(_ b: String) -> String {
        switch b {
        case "sv": return "Sozialverhalten"
        case "lav": return "Lern- und Arbeitsverhalten"
        default: return Zeugnis.fachName(b)
        }
    }

    /// Mögliche Bezüge eines Bereichs (für die Auswahl beim Bearbeiten), mit Namen.
    static func bezuege(_ b: String) -> [(id: String, name: String)] {
        switch b {
        case "sv": return Bausteine.sozial.map { ($0.id, $0.name) }
        case "lav": return Bausteine.lernArbeit.map { ($0.id, $0.name) }
        default:
            if let ks = Bausteine.kompetenzen[b] {
                return ks.enumerated().map { (Bausteine.kompetenzID(b, $0.offset), $0.element) }
            }
            return [(Bausteine.fachID(b), "Fach insgesamt")]
        }
    }
}

/// Inhalt eines Selbsteinschätzungs- oder Rückmeldebogens.
struct LEGBogen {
    struct Zeile { let text: String; let stufe: Int? }
    struct Abschnitt { let titel: String; var zeilen: [Zeile] }
    var ich: Bool
    var schule: String
    var schuljahr: String
    var name: String
    var klasse: String
    var klassenleitung: String
    var abschnitte: [Abschnitt]
    var titel: String { ich ? "Meine Selbsteinschätzung" : "Rückmeldung zum Lernentwicklungsgespräch" }
}

extension SyncStore {
    /// Bearbeitbare Sätze der LEG-Bögen.
    var legSaetze: [LEGSatz] { zeugnisVorgaben.legSaetze ?? LEGSaetze.standard }

    func setzeLEGSaetze(_ l: [LEGSatz]?) {
        var v = zeugnisVorgaben
        v.legSaetze = l
        setzeZeugnisVorgaben(v)
    }

    /// Bogen für ein Kind. Beide Bögen haben dieselben Sätze (Selbsteinschätzung in Ich-Form, Rückmeldung in Du-Form);
    /// im Rückmeldebogen ist der Smiley der Einschätzung aus dem LEG-Tool (Bezug des Satzes) markiert.
    func legBogen(_ e: ZeugnisEintrag, klasse k: Klasse, schueler s: Schueler, ich: Bool) -> LEGBogen {
        let saetze = legSaetze
        func zeilen(_ l: [LEGSatz]) -> [LEGBogen.Zeile] {
            l.filter(\.aktiv).map { LEGBogen.Zeile(text: ich ? $0.ich : $0.du, stufe: ich ? nil : e.stufen[$0.bezug].map(Bausteine.legendeIndex)) }
        }
        var abschnitte: [LEGBogen.Abschnitt] = []
        for b in ["sv", "lav"] {
            abschnitte.append(.init(titel: LEGSatz.bereichTitel(b), zeilen: zeilen(saetze.filter { $0.bereich == b })))
        }
        for f in zeugnisFaecher(e) where !Faecher.ohneNoten.contains(f) && f != "Klassenrat" {
            let eigene = saetze.filter { $0.bereich == f }
            // Fach ohne eigene Sätze: ein allgemeiner Satz. Sind alle Sätze eines Fachs abgewählt, entfällt das Fach.
            let l = eigene.isEmpty
                ? [LEGSatz(bezug: Bausteine.fachID(f), ich: LEGSaetze.satz(fach: f, kompetenz: nil, ich: true),
                           du: LEGSaetze.satz(fach: f, kompetenz: nil, ich: false))]
                : eigene
            abschnitte.append(.init(titel: LEGSatz.bereichTitel(f), zeilen: zeilen(l)))
        }
        return LEGBogen(ich: ich, schule: zeugnisVorgaben.schule, schuljahr: e.schuljahr, name: "\(s.vorname) \(s.nachname)",
                        klasse: k.name, klassenleitung: zeugnisVorgaben.klassenleitung,
                        abschnitte: abschnitte.filter { !$0.zeilen.isEmpty })
    }
}

// MARK: - Sätze bearbeiten

/// Bearbeiten der Sätze des Selbsteinschätzungsbogens (der Rückmeldebogen übernimmt dieselben Sätze in Du-Form).
struct LEGSaetzeView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State private var l: [LEGSatz] = []
    @State private var geladen = false

    private var bereiche: [String] {
        var b = ["sv", "lav"]
        for x in l.map(\.bereich) where !b.contains(x) { b.append(x) }
        return b
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Diese Sätze stehen auf dem Selbsteinschätzungsbogen (Ich-Form). Der Rückmeldebogen enthält dieselben Sätze in Du-Form; markiert wird der Smiley deiner Einschätzung im LEG-Tool zum gewählten Bezug. Fächer ohne eigene Sätze erhalten einen allgemeinen Satz.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                ForEach(bereiche, id: \.self) { b in
                    Section(LEGSatz.bereichTitel(b)) {
                        ForEach($l) { $satz in
                            if satz.bereich == b { zeile($satz, bereich: b) }
                        }
                        Button {
                            let bezug = LEGSatz.bezuege(b).first?.id ?? Bausteine.fachID(b)
                            l.append(LEGSatz(bezug: bezug, ich: "Ich ", du: "Du "))
                        } label: { Label("Satz hinzufügen", systemImage: "plus") }
                    }
                }
                Section {
                    Menu {
                        ForEach(Zeugnis.sortiert(Faecher.mitNoten.filter { !bereiche.contains($0) && $0 != "Klassenrat" }), id: \.self) { f in
                            Button(Zeugnis.fachName(f)) {
                                l.append(LEGSatz(bezug: LEGSatz.bezuege(f).first?.id ?? Bausteine.fachID(f),
                                                 ich: LEGSaetze.satz(fach: f, kompetenz: nil, ich: true),
                                                 du: LEGSaetze.satz(fach: f, kompetenz: nil, ich: false)))
                            }
                        }
                    } label: { Label("Sätze für ein weiteres Fach", systemImage: "books.vertical") }
                    Button("Auf Standard zurücksetzen", role: .destructive) { l = LEGSaetze.standard }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Selbsteinschätzungsbogen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        let bereinigt = l.filter { !$0.ich.trimmingCharacters(in: .whitespaces).isEmpty }
                        let schluessel: ([LEGSatz]) -> [String] = { $0.map { "\($0.bezug)|\($0.ich)|\($0.du)|\($0.aktiv)" } }
                        store.setzeLEGSaetze(schluessel(bereinigt) == schluessel(LEGSaetze.standard) ? nil : bereinigt)
                        dismiss()
                    }
                }
            }
            .onAppear { if !geladen { l = store.legSaetze; geladen = true } }
        }
        .frame(minWidth: 620, minHeight: 640)
    }

    private func zeile(_ satz: Binding<LEGSatz>, bereich b: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle("Auf dem Bogen", isOn: satz.aktiv).labelsHidden()
                Picker("Bezug", selection: satz.bezug) {
                    ForEach(LEGSatz.bezuege(b), id: \.id) { Text($0.name).tag($0.id) }
                }
                .pickerStyle(.menu).fixedSize()
                Spacer()
                Button(role: .destructive) { l.removeAll { $0.id == satz.wrappedValue.id } } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
            }
            TextField("Ich-Satz (Selbsteinschätzung)", text: satz.ich, axis: .vertical).textFieldStyle(.roundedBorder)
            TextField("Du-Satz (Rückmeldung)", text: satz.du, axis: .vertical).textFieldStyle(.roundedBorder)
        }
        .opacity(satz.wrappedValue.aktiv ? 1 : 0.5)
        .padding(.vertical, 4)
    }
}

/// Satz der Bögen (auch die Smiley-Raster im Protokoll).
@MainActor
enum LEGBogenPDF {
    static let spalte: CGFloat = 44
    static let woerter = ["fast immer", "oft", "teilweise", "zu wenig"]

    /// Abschnittstitel links, rechts die vier Smileys mit kleiner Beschriftung.
    static func kopfZeile(_ titel: String, _ s: PDFSatz) {
        let w = s.innen - 4 * spalte
        let t = PDFSatz.text(titel, groesse: 11, fett: true, ausrichtung: .links)
        s.brauche(max(s.hoehe(t, breite: w - 8), 30) + 26)
        let y0 = s.y
        s.schreibe(t, x: s.links, breite: w - 8, dy: 4)
        for i in 0..<4 {
            let x = s.links + w + CGFloat(i) * spalte
            s.smiley(CGRect(x: x + spalte / 2 - 8, y: y0, width: 16, height: 16), stufe: i)
            s.schreibe(PDFSatz.text(woerter[i], groesse: 6.5, ausrichtung: .mitte, grau: true), x: x, breite: spalte, dy: 18)
        }
        s.abstand(30)
        s.linie(dick: 0.4)
        s.abstand(4)
    }

    /// Eine Zeile: Text links, vier Smileys rechts (die gewählte Stufe hervorgehoben).
    static func zeile(_ text: NSAttributedString, stufe: Int?, _ s: PDFSatz) {
        let w = s.innen - 4 * spalte
        let h = max(s.hoehe(text, breite: w - 8), 18)
        s.brauche(h + 6)
        let y0 = s.y
        s.schreibe(text, x: s.links, breite: w - 8, dy: max(0, (18 - s.hoehe(text, breite: w - 8)) / 2))
        for i in 0..<4 {
            let x = s.links + w + CGFloat(i) * spalte
            s.smiley(CGRect(x: x + spalte / 2 - 9, y: y0, width: 18, height: 18), stufe: i, an: stufe == i)
        }
        s.abstand(h + 6)
    }

    /// Mehrere Bögen in einer PDF-Datei (A4, je Bogen 4 Seiten).
    static func pdf(_ boegen: [LEGBogen], name: String) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(name.replacingOccurrences(of: "/", with: "-") + ".pdf")
        guard let s = PDFSatz(url: url) else { return nil }
        for b in boegen {
            s.fusszeile = "\(b.name), \(b.titel) \(b.schuljahr)"
            s.folgeKopf = nil
            bogen(b, s)
            s.vierSeitig()
        }
        s.schliessen()
        return url
    }

    private static func bogen(_ b: LEGBogen, _ s: PDFSatz) {
        s.neuesDokument()
        s.logo(hoehe: 40)
        s.block(PDFSatz.text(b.schule, groesse: 12, fett: true, ausrichtung: .links))
        s.block(PDFSatz.text("Mittelschule · Schuljahr \(b.schuljahr)", groesse: 10, ausrichtung: .links, grau: true))
        s.abstand(20)
        s.block(PDFSatz.text(b.titel.uppercased(), groesse: 16, fett: true, ausrichtung: .mitte))
        s.abstand(12)
        s.zeile(PDFSatz.text(b.name, groesse: 13, fett: true, ausrichtung: .links),
                PDFSatz.text("Klasse " + b.klasse, groesse: 11, ausrichtung: .links), rechtsBreite: 140)
        s.abstand(6)
        s.linie(dick: 0.8)
        s.abstand(10)
        s.block(PDFSatz.text(b.ich
            ? "Lies jeden Satz und kreuze den Smiley an, der für dich am besten passt. Es gibt keine falschen Antworten. Bring den Bogen zum Gespräch mit."
            : "So schätzen deine Lehrkräfte dich in diesem Schulhalbjahr ein. Der markierte Smiley zeigt, wie oft dir das schon gelingt.",
            groesse: 10, ausrichtung: .links))
        s.abstand(12)
        for a in b.abschnitte {
            kopfZeile(a.titel, s)
            for z in a.zeilen { zeile(PDFSatz.text(z.text, groesse: 10, ausrichtung: .links), stufe: z.stufe, s) }
            s.abstand(10)
        }
        let fragen = b.ich
            ? ["Darauf bin ich in diesem Halbjahr stolz:", "Das fällt mir noch schwer:", "Das möchte ich bis zum Sommer schaffen:", "Dabei können mir meine Lehrkräfte oder meine Eltern helfen:"]
            : ["Das kannst du besonders gut:", "Daran kannst du weiterarbeiten:"]
        for f in fragen {
            s.brauche(70)
            s.block(PDFSatz.text(f, groesse: 10.5, fett: true, ausrichtung: .links))
            for _ in 0..<2 { s.abstand(22); s.linie(dick: 0.4) }
            s.abstand(12)
        }
        s.brauche(80)
        s.abstand(30)
        s.unterschriften(b.ich ? [("Schülerin/Schüler", "")] : [("Klassenleitung", b.klassenleitung)])
    }
}
