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
    /// Bogen für ein Kind. `ich` = Selbsteinschätzung (leer), sonst Rückmeldung mit den Stufen der Lehrkraft.
    func legBogen(_ e: ZeugnisEintrag, klasse k: Klasse, schueler s: Schueler, ich: Bool) -> LEGBogen {
        func stufe(_ tb: String) -> Int? { ich ? nil : e.stufen[tb].map(Bausteine.legendeIndex) }
        var abschnitte: [LEGBogen.Abschnitt] = []
        for (titel, teil) in [("Sozialverhalten", Bausteine.sozial), ("Lern- und Arbeitsverhalten", Bausteine.lernArbeit)] {
            let z = teil.compactMap { t -> LEGBogen.Zeile? in
                guard let sa = LEGSaetze.verhalten[t.id] else { return nil }
                return LEGBogen.Zeile(text: ich ? sa.ich : sa.du, stufe: stufe(t.id))
            }
            abschnitte.append(.init(titel: titel, zeilen: ich ? z : z.filter { $0.stufe != nil }))
        }
        for f in zeugnisFaecher(e) where !Faecher.ohneNoten.contains(f) && f != "Klassenrat" {
            var z: [LEGBogen.Zeile] = []
            if let ks = Bausteine.kompetenzen[f] {
                for (i, kn) in ks.enumerated() {
                    z.append(.init(text: LEGSaetze.satz(fach: f, kompetenz: kn, ich: ich), stufe: stufe(Bausteine.kompetenzID(f, i))))
                }
            } else {
                z.append(.init(text: LEGSaetze.satz(fach: f, kompetenz: nil, ich: ich), stufe: stufe(Bausteine.fachID(f))))
            }
            if !ich { z = z.filter { $0.stufe != nil } }
            if !z.isEmpty { abschnitte.append(.init(titel: Zeugnis.fachName(f), zeilen: z)) }
        }
        return LEGBogen(ich: ich, schule: zeugnisVorgaben.schule, schuljahr: e.schuljahr, name: "\(s.vorname) \(s.nachname)",
                        klasse: k.name, klassenleitung: zeugnisVorgaben.klassenleitung,
                        abschnitte: abschnitte.filter { !$0.zeilen.isEmpty })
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
