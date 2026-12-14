import Foundation

// Zeugniserstellung nach MSO § 18, den Zeugnismustern der Mittelschule und den Zeugnisvorgaben der JPW
// (Zwischenzeugnis im Präsens, sonst Präteritum; Name, „der Schüler/die Schülerin“ und Pronomen wechseln ab;
// Kategorien erscheinen nicht im Zeugnis; nach jedem Absatz „-/-“). Fachliche Grundlage: docs/zeugniserstellung-bayern.md

/// Art des Zeugnisses.
enum ZeugnisArt: String, Codable, CaseIterable, Identifiable {
    case zwischen = "Zwischenzeugnis", jahres = "Jahreszeugnis", abschluss = "Abschlusszeugnis", leg = "Lernentwicklungsgespräch"
    init(from d: Decoder) throws {
        self = ZeugnisArt(rawValue: try d.singleValueContainer().decode(String.self)) ?? .zwischen
    }
    var id: String { rawValue }
    /// JPW: Zwischenzeugnis (und LEG zum Halbjahr) im Präsens, alle anderen Zeugnisse im Präteritum.
    var praesens: Bool { self == .zwischen || self == .leg }
    var halbjahr: String { praesens ? "ersten" : "zweiten" }
    /// Welche Arten es in einer Jahrgangsstufe gibt (MSO § 18 Abs. 9, 10).
    static func moeglich(jahrgang: Int?) -> [ZeugnisArt] {
        guard let j = jahrgang else { return [.zwischen, .jahres] }
        if j == 9 || j == 10 { return [.zwischen, .jahres, .abschluss] }
        if j <= 7 { return [.zwischen, .leg, .jahres] }
        return [.zwischen, .jahres]
    }
}

/// Gefährdung des Vorrückens im Zwischenzeugnis (Abstufung laut JPW-Vorgaben).
enum Gefaehrdung: String, Codable, CaseIterable {
    case keine = "Keine", beiAbsinken = "Bei weiterem Absinken", gefaehrdet = "Gefährdet", sehr = "Sehr gefährdet"
    init(from d: Decoder) throws {
        self = Gefaehrdung(rawValue: try d.singleValueContainer().decode(String.self)) ?? .keine
    }
    func satz(jahrgang: Int?) -> String? {
        let was = (jahrgang ?? 0) >= 9 ? "der erfolgreiche Abschluss der Mittelschule" : "das Vorrücken in die nächste Jahrgangsstufe"
        switch self {
        case .keine: return nil
        case .beiAbsinken: return "Bei weiterem Absinken der Leistungen ist \(was) gefährdet."
        case .gefaehrdet: return Self.gross(was) + " ist gefährdet."
        case .sehr: return Self.gross(was) + " ist sehr gefährdet."
        }
    }
    private static func gross(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}

/// Zielvereinbarung im Lernentwicklungsgespräch (ISB: 1 bis höchstens 3 Ziele, Ich-Form).
struct LEGZiel: Codable, Equatable, Hashable, Identifiable {
    var id = UUID()
    var ziel = ""
    var weg = ""
    var hilfe = ""
    var bis: Date? = nil
}

/// Zeugnis einer Schülerin / eines Schülers in einem Schuljahr (je Zeugnisart ein Datensatz).
struct ZeugnisEintrag: SyncRecord {
    var id = UUID()
    var klasse: UUID
    var schueler: UUID
    var schuljahr: String
    var art: ZeugnisArt
    /// Teilbereich-ID → Stufe „1“…„5b“ oder „e:<UUID>“ (eigener Baustein).
    var stufen: [String: String] = [:]
    /// Feld-ID → von Hand geänderter Text (sonst wird der Text aus den Bausteinen erzeugt).
    var texte: [String: String] = [:]
    /// Fach → „1“…„6“, „i. L.“ oder „–“ (keine Note).
    var noten: [String: String] = [:]
    /// Zusätzlich aufgenommene Fächer (z. B. von Fachlehrkräften).
    var faecher: [String]? = nil
    /// Ausgeblendete Fächer.
    var ohneFaecher: [String]? = nil
    var engagement: String = ""
    var bemerkungen: String = ""
    var gefaehrdung: Gefaehrdung? = nil
    /// Gesamtnote der Projektprüfung (Jgst. 9).
    var projektNote: Int? = nil
    var ziele: [LEGZiel]? = nil
    var fertig: Bool? = nil
    var geaendert = Date()
    var geloescht = false
}

/// Eigener Textbaustein der Lehrkraft (oder geänderter Wortlaut eines Vermerks: teilbereich „vermerk.<id>“).
struct ZeugnisBaustein: SyncRecord {
    var id = UUID()
    var teilbereich: String
    var stufe: String
    var praesens: String
    var praeteritum: String = ""
    var geaendert = Date()
    var geloescht = false

    func text(praesens p: Bool) -> String {
        p || praeteritum.trimmingCharacters(in: .whitespaces).isEmpty ? praesens : praeteritum
    }
}

/// Angaben für die Zeugnisse, die nicht je Schüler sind.
struct ZeugnisVorgaben: Codable, Equatable {
    var schule = "Johann-Peter-Wagner-Mittelschule Theres"
    var ort = "Theres"
    var schulleitung = ""
    var klassenleitung = ""
    /// Nach jedem Absatz „-/-“ (JPW-Vorgabe; laut Zeugnismuster Nr. 1.2 nicht mehr erforderlich).
    var strichStrich = true
    /// Zeugnisdatum je Art (ISO-Datum).
    var datum: [String: String] = [:]
}

// MARK: - Schuljahr und Termine

enum ZeugnisTermine {
    /// „2026/27“
    static var schuljahr: String {
        let j = Tag.cal.component(.year, from: Schuljahr.beginn)
        return "\(j)/\(String(j + 1).suffix(2))"
    }

    /// Ausgabetag laut MSO § 18 Abs. 1 (Schuljahr 2026/27).
    static func standardDatum(_ art: ZeugnisArt) -> Date {
        switch art {
        case .zwischen, .leg: return Tag.parse("2027-02-19")
        case .jahres, .abschluss: return Tag.parse("2027-07-30")
        }
    }
}

// MARK: - Teilbereiche und Bausteine

/// Ein Teilbereich mit Bausteinen je Stufe (Präsens, Präteritum).
struct Teilbereich: Identifiable {
    let id: String
    let name: String
    let bausteine: [String: (String, String)]
}

/// Platzhalter in Bausteinen:
/// [N] Name/Pronomen/„der Schüler“ im Nominativ (wechselt ab), [D] dasselbe im Dativ,
/// [er] er/sie, [ihm] ihm/ihr, [ihn] ihn/sie, [sein]e sein/ihr + Endung, [VN] Vor- und Nachname,
/// [DS] der Schüler/die Schülerin, {K} Kompetenzbereich, {F} Fach.
enum Bausteine {
    static let stufen = ["1", "2", "3", "4", "5a", "5b"]

    /// Legende im Lernentwicklungsgespräch.
    static func legende(_ stufe: String) -> String {
        switch stufe {
        case "1": return "fast immer"
        case "2": return "oft"
        case "3", "4": return "teilweise"
        default: return "zu wenig"
        }
    }
    static let legendeStufen = ["fast immer", "oft", "teilweise", "zu wenig"]
    static func legendeIndex(_ stufe: String) -> Int {
        switch stufe { case "1": return 0; case "2": return 1; case "3", "4": return 2; default: return 3 }
    }

    static let sozial: [Teilbereich] = [
        Teilbereich(id: "sv.verantwortung", name: "Soziale Verantwortung", bausteine: [
            "1": ("[N] hält sich in vorbildlicher Weise an vereinbarte Regeln und übernimmt selbstständig Verantwortung für die Klassengemeinschaft.",
                  "[N] hielt sich in vorbildlicher Weise an vereinbarte Regeln und übernahm selbstständig Verantwortung für die Klassengemeinschaft."),
            "2": ("[N] hält sich zuverlässig an vereinbarte Regeln und geht achtsam mit Mitschülerinnen, Mitschülern und Material um.",
                  "[N] hielt sich zuverlässig an vereinbarte Regeln und ging achtsam mit Mitschülerinnen, Mitschülern und Material um."),
            "3": ("[N] hält sich meist an vereinbarte Regeln und ist hilfsbereit, wenn [er] darum gebeten wird.",
                  "[N] hielt sich meist an vereinbarte Regeln und war hilfsbereit, wenn [er] darum gebeten wurde."),
            "4": ("[N] hält sich teilweise an vereinbarte Regeln; Erinnerungen helfen [ihm], diese einzuhalten.",
                  "[N] hielt sich teilweise an vereinbarte Regeln; Erinnerungen halfen [ihm], diese einzuhalten."),
            "5a": ("[D] fällt es noch schwer, sich an vereinbarte Regeln zu halten. Es wird empfohlen, die Klassenregeln gemeinsam zu wiederholen.",
                   "[D] fiel es noch schwer, sich an vereinbarte Regeln zu halten. Es wurde empfohlen, die Klassenregeln gemeinsam zu wiederholen."),
            "5b": ("[N] hält sich bisher nicht an vereinbarte Regeln. Feste Absprachen mit der Klassenleitung können [ihm] helfen.",
                   "[N] hielt sich bisher nicht an vereinbarte Regeln. Feste Absprachen mit der Klassenleitung konnten [ihm] helfen.")
        ]),
        Teilbereich(id: "sv.kooperation", name: "Kooperation", bausteine: [
            "1": ("[N] arbeitet mit allen Mitschülerinnen und Mitschülern zielgerichtet zusammen und bringt die Gruppe durch eigene Ideen voran.",
                  "[N] arbeitete mit allen Mitschülerinnen und Mitschülern zielgerichtet zusammen und brachte die Gruppe durch eigene Ideen voran."),
            "2": ("[N] arbeitet in Partner- und Gruppenarbeiten verlässlich mit und übernimmt Aufgaben im Team.",
                  "[N] arbeitete in Partner- und Gruppenarbeiten verlässlich mit und übernahm Aufgaben im Team."),
            "3": ("[N] arbeitet in Gruppen meist konstruktiv mit.",
                  "[N] arbeitete in Gruppen meist konstruktiv mit."),
            "4": ("[N] beteiligt sich an Gruppenarbeiten, wenn die Aufgaben klar verteilt sind.",
                  "[N] beteiligte sich an Gruppenarbeiten, wenn die Aufgaben klar verteilt waren."),
            "5a": ("[D] gelingt die Zusammenarbeit in der Gruppe bisher selten; feste Rollen in der Gruppe können [ihm] helfen.",
                   "[D] gelang die Zusammenarbeit in der Gruppe bisher selten; feste Rollen in der Gruppe konnten [ihm] helfen."),
            "5b": ("[D] gelingt die Zusammenarbeit mit anderen noch nicht. Kleine Partneraufgaben mit klaren Absprachen werden empfohlen.",
                   "[D] gelang die Zusammenarbeit mit anderen noch nicht. Kleine Partneraufgaben mit klaren Absprachen wurden empfohlen.")
        ]),
        Teilbereich(id: "sv.kommunikation", name: "Kommunikation", bausteine: [
            "1": ("[N] hört anderen aufmerksam zu, äußert [sein]e Meinung sachlich und begründet sie überzeugend.",
                  "[N] hörte anderen aufmerksam zu, äußerte [sein]e Meinung sachlich und begründete sie überzeugend."),
            "2": ("[N] hält Gesprächsregeln ein und bringt sich mit passenden Beiträgen ein.",
                  "[N] hielt Gesprächsregeln ein und brachte sich mit passenden Beiträgen ein."),
            "3": ("[N] hält Gesprächsregeln meist ein.",
                  "[N] hielt Gesprächsregeln meist ein."),
            "4": ("[N] hält Gesprächsregeln teilweise ein; es fällt [ihm] noch schwer, andere ausreden zu lassen.",
                  "[N] hielt Gesprächsregeln teilweise ein; es fiel [ihm] noch schwer, andere ausreden zu lassen."),
            "5a": ("[N] braucht noch häufig Erinnerungen an die Gesprächsregeln.",
                   "[N] brauchte noch häufig Erinnerungen an die Gesprächsregeln."),
            "5b": ("[N] hält Gesprächsregeln noch nicht ein. Es wird empfohlen, die Gesprächsregeln gemeinsam zu üben.",
                   "[N] hielt Gesprächsregeln noch nicht ein. Es wurde empfohlen, die Gesprächsregeln gemeinsam zu üben.")
        ]),
        Teilbereich(id: "sv.konflikt", name: "Konfliktverhalten", bausteine: [
            "1": ("[N] löst Konflikte selbstständig und fair und vermittelt auch zwischen anderen.",
                  "[N] löste Konflikte selbstständig und fair und vermittelte auch zwischen anderen."),
            "2": ("[N] trägt Meinungsverschiedenheiten sachlich aus und sucht nach gemeinsamen Lösungen.",
                  "[N] trug Meinungsverschiedenheiten sachlich aus und suchte nach gemeinsamen Lösungen."),
            "3": ("[N] löst Konflikte meist friedlich; bei Bedarf nimmt [er] Hilfe an.",
                  "[N] löste Konflikte meist friedlich; bei Bedarf nahm [er] Hilfe an."),
            "4": ("[D] gelingt es mit Unterstützung, Konflikte friedlich zu lösen.",
                  "[D] gelang es mit Unterstützung, Konflikte friedlich zu lösen."),
            "5a": ("[N] braucht bei Konflikten noch häufig die Hilfe Erwachsener; ein ruhiges Gespräch nach dem Streit hilft [ihm].",
                   "[N] brauchte bei Konflikten noch häufig die Hilfe Erwachsener; ein ruhiges Gespräch nach dem Streit half [ihm]."),
            "5b": ("[D] gelingt es noch nicht, Konflikte friedlich zu lösen. Es wird empfohlen, Streitschlichtung in Anspruch zu nehmen.",
                   "[D] gelang es noch nicht, Konflikte friedlich zu lösen. Es wurde empfohlen, Streitschlichtung in Anspruch zu nehmen.")
        ])
    ]

    static let lernArbeit: [Teilbereich] = [
        Teilbereich(id: "lav.interesse", name: "Interesse und Motivation", bausteine: [
            "1": ("[N] zeigt großes Interesse am Unterricht, stellt weiterführende Fragen und bringt sich mit eigenen Ideen ein.",
                  "[N] zeigte großes Interesse am Unterricht, stellte weiterführende Fragen und brachte sich mit eigenen Ideen ein."),
            "2": ("[N] arbeitet interessiert und aktiv im Unterricht mit.",
                  "[N] arbeitete interessiert und aktiv im Unterricht mit."),
            "3": ("[N] beteiligt sich meist interessiert am Unterricht.",
                  "[N] beteiligte sich meist interessiert am Unterricht."),
            "4": ("[N] beteiligt sich vor allem bei Themen, die [ihn] ansprechen.",
                  "[N] beteiligte sich vor allem bei Themen, die [ihn] ansprachen."),
            "5a": ("[N] lässt sich bisher nur selten zur Mitarbeit motivieren.",
                   "[N] ließ sich bisher nur selten zur Mitarbeit motivieren."),
            "5b": ("[N] beteiligt sich bisher nicht am Unterricht. Kleine, erreichbare Ziele können [ihm] helfen.",
                   "[N] beteiligte sich bisher nicht am Unterricht. Kleine, erreichbare Ziele konnten [ihm] helfen.")
        ]),
        Teilbereich(id: "lav.konzentration", name: "Konzentration und Ausdauer", bausteine: [
            "1": ("[N] arbeitet ausdauernd und hochkonzentriert, auch über längere Phasen.",
                  "[N] arbeitete ausdauernd und hochkonzentriert, auch über längere Phasen."),
            "2": ("[N] arbeitet konzentriert und bleibt bei Aufgaben dran.",
                  "[N] arbeitete konzentriert und blieb bei Aufgaben dran."),
            "3": ("[N] arbeitet meist konzentriert; bei längeren Aufgaben lässt die Ausdauer nach.",
                  "[N] arbeitete meist konzentriert; bei längeren Aufgaben ließ die Ausdauer nach."),
            "4": ("[N] lässt sich leicht ablenken; kurze Arbeitsphasen helfen [ihm].",
                  "[N] ließ sich leicht ablenken; kurze Arbeitsphasen halfen [ihm]."),
            "5a": ("[D] fällt es noch schwer, sich auf Aufgaben zu konzentrieren.",
                   "[D] fiel es noch schwer, sich auf Aufgaben zu konzentrieren."),
            "5b": ("[D] gelingt es noch nicht, sich auf Aufgaben zu konzentrieren. Ein ruhiger Arbeitsplatz wird empfohlen.",
                   "[D] gelang es noch nicht, sich auf Aufgaben zu konzentrieren. Ein ruhiger Arbeitsplatz wurde empfohlen.")
        ]),
        Teilbereich(id: "lav.organisation", name: "Lernorganisation", bausteine: [
            "1": ("[N] plant [sein]e Arbeit selbstständig, führt Hefte vorbildlich und hat Material stets vollständig dabei.",
                  "[N] plante [sein]e Arbeit selbstständig, führte Hefte vorbildlich und hatte Material stets vollständig dabei."),
            "2": ("[N] arbeitet sorgfältig und erledigt Hausaufgaben zuverlässig.",
                  "[N] arbeitete sorgfältig und erledigte Hausaufgaben zuverlässig."),
            "3": ("[N] erledigt Aufgaben meist vollständig und ordentlich.",
                  "[N] erledigte Aufgaben meist vollständig und ordentlich."),
            "4": ("[N] braucht Unterstützung beim Ordnen von Material und beim vollständigen Erledigen der Hausaufgaben.",
                  "[N] brauchte Unterstützung beim Ordnen von Material und beim vollständigen Erledigen der Hausaufgaben."),
            "5a": ("[N] hat Material und Hausaufgaben selten vollständig; ein täglicher Blick ins Hausaufgabenheft wird empfohlen.",
                   "[N] hatte Material und Hausaufgaben selten vollständig; ein täglicher Blick ins Hausaufgabenheft wurde empfohlen."),
            "5b": ("[N] hat Material und Hausaufgaben bisher nicht vollständig. Eine tägliche Kontrolle des Hausaufgabenhefts wird empfohlen.",
                   "[N] hatte Material und Hausaufgaben bisher nicht vollständig. Eine tägliche Kontrolle des Hausaufgabenhefts wurde empfohlen.")
        ]),
        Teilbereich(id: "lav.reflexion", name: "Lernreflexion", bausteine: [
            "1": ("[N] schätzt [sein]e Leistungen realistisch ein und leitet selbstständig nächste Lernschritte ab.",
                  "[N] schätzte [sein]e Leistungen realistisch ein und leitete selbstständig nächste Lernschritte ab."),
            "2": ("[N] kann [sein]e Stärken und Schwächen benennen.",
                  "[N] konnte [sein]e Stärken und Schwächen benennen."),
            "3": ("[N] schätzt [sein]e Leistungen meist zutreffend ein.",
                  "[N] schätzte [sein]e Leistungen meist zutreffend ein."),
            "4": ("[D] gelingt die Einschätzung der eigenen Leistung mit Unterstützung.",
                  "[D] gelang die Einschätzung der eigenen Leistung mit Unterstützung."),
            "5a": ("[D] fällt es noch schwer, das eigene Lernen einzuschätzen.",
                   "[D] fiel es noch schwer, das eigene Lernen einzuschätzen."),
            "5b": ("[D] gelingt es noch nicht, das eigene Lernen einzuschätzen. Gemeinsame Rückmeldegespräche werden empfohlen.",
                   "[D] gelang es noch nicht, das eigene Lernen einzuschätzen. Gemeinsame Rückmeldegespräche wurden empfohlen.")
        ])
    ]

    /// Kompetenzbereiche nach LehrplanPLUS Mittelschule (wie in der edoop-Vorlage).
    static let kompetenzen: [String: [String]] = [
        "Deutsch": ["Sprechen und Zuhören", "Lesen – mit Texten und weiteren Medien umgehen", "Schreiben", "Sprachgebrauch"],
        "Mathematik": ["Zahlen und Operationen", "Sachaufgaben", "Größen und Messen", "Raum und Form", "Funktionaler Zusammenhang", "Daten und Zufall"],
        "Englisch": ["Wortschatz und dessen Anwendung in Sprache und Schrift", "Aussprache und Intonation", "Grammatik", "Hörverstehen", "Schreiben"]
    ]

    /// Kurzform für den Fließtext.
    static func kurz(_ k: String) -> String {
        switch k {
        case "Lesen – mit Texten und weiteren Medien umgehen": return "Lesen"
        case "Wortschatz und dessen Anwendung in Sprache und Schrift": return "Wortschatz"
        case "Funktionaler Zusammenhang": return "funktionaler Zusammenhang"
        default: return k
        }
    }

    static func kompetenzID(_ fach: String, _ i: Int) -> String { "k.\(fach).\(i)" }
    static func fachID(_ fach: String) -> String { "f.\(fach)" }

    /// Kompetenzbereich eines Fachs (Deutsch, Mathematik, Englisch).
    static let kompetenzSatz: [String: (String, String)] = [
        "1": ("Im Bereich {K} zeigt [N] sehr sichere Kenntnisse und wendet sie auch bei anspruchsvollen Aufgaben selbstständig an.",
              "Im Bereich {K} zeigte [N] sehr sichere Kenntnisse und wandte sie auch bei anspruchsvollen Aufgaben selbstständig an."),
        "2": ("Im Bereich {K} verfügt [N] über sichere Kenntnisse und arbeitet gewissenhaft.",
              "Im Bereich {K} verfügte [N] über sichere Kenntnisse und arbeitete gewissenhaft."),
        "3": ("Im Bereich {K} zeigt [N] überwiegend sichere Kenntnisse.",
              "Im Bereich {K} zeigte [N] überwiegend sichere Kenntnisse."),
        "4": ("Im Bereich {K} löst [N] Aufgaben teilweise sicher; regelmäßiges Üben hilft [ihm].",
              "Im Bereich {K} löste [N] Aufgaben teilweise sicher; regelmäßiges Üben half [ihm]."),
        "5a": ("Im Bereich {K} hat [N] noch deutliche Lücken; gezieltes Wiederholen der Grundlagen wird empfohlen.",
               "Im Bereich {K} hatte [N] noch deutliche Lücken; gezieltes Wiederholen der Grundlagen wurde empfohlen."),
        "5b": ("Im Bereich {K} sind bei [D] noch keine gesicherten Grundkenntnisse erkennbar; regelmäßiges Üben mit Unterstützung wird empfohlen.",
               "Im Bereich {K} waren bei [D] noch keine gesicherten Grundkenntnisse erkennbar; regelmäßiges Üben mit Unterstützung wurde empfohlen.")
    ]

    /// Bemerkung für Fächer ohne Kompetenzraster.
    static let fachSatz: [String: (String, String)] = [
        "1": ("Im Fach {F} arbeitet [N] stets interessiert mit und zeigt sehr sichere Kenntnisse.",
              "Im Fach {F} arbeitete [N] stets interessiert mit und zeigte sehr sichere Kenntnisse."),
        "2": ("Im Fach {F} arbeitet [N] interessiert mit und zeigt sichere Kenntnisse.",
              "Im Fach {F} arbeitete [N] interessiert mit und zeigte sichere Kenntnisse."),
        "3": ("Im Fach {F} arbeitet [N] meist mit und zeigt überwiegend sichere Kenntnisse.",
              "Im Fach {F} arbeitete [N] meist mit und zeigte überwiegend sichere Kenntnisse."),
        "4": ("Im Fach {F} arbeitet [N] teilweise mit; regelmäßiges Wiederholen hilft [ihm].",
              "Im Fach {F} arbeitete [N] teilweise mit; regelmäßiges Wiederholen half [ihm]."),
        "5a": ("Im Fach {F} hat [N] noch deutliche Lücken; regelmäßiges Wiederholen wird empfohlen.",
               "Im Fach {F} hatte [N] noch deutliche Lücken; regelmäßiges Wiederholen wurde empfohlen."),
        "5b": ("Im Fach {F} sind bei [D] noch keine gesicherten Grundkenntnisse erkennbar; Üben mit Unterstützung wird empfohlen.",
               "Im Fach {F} waren bei [D] noch keine gesicherten Grundkenntnisse erkennbar; Üben mit Unterstützung wurde empfohlen.")
    ]

    /// Alle Teilbereiche (für eigene Bausteine).
    static var alleTeilbereiche: [(id: String, name: String)] {
        typealias T = (id: String, name: String)
        var liste: [T] = []
        for t in sozial { liste.append((id: t.id, name: "Sozialverhalten: " + t.name)) }
        for t in lernArbeit { liste.append((id: t.id, name: "Lern- und Arbeitsverhalten: " + t.name)) }
        for f in kompetenzen.keys.sorted() {
            let ks: [String] = kompetenzen[f] ?? []
            for (i, k) in ks.enumerated() { liste.append((id: kompetenzID(f, i), name: f + ": " + k)) }
        }
        liste.append((id: "f.alle", name: "Bemerkung zu einem Fach"))
        liste.append((id: "engagement", name: "Zusätzliches Engagement"))
        return liste
    }

    /// Muster für „Zusätzliches Engagement“ (Präsens, Präteritum).
    static let engagement: [(String, String, String)] = [
        ("Klassensprecher/in", "[N] engagiert sich als [Klassensprecher].", "[N] engagierte sich als [Klassensprecher]."),
        ("Schülerrat", "[N] engagiert sich im Schülerrat.", "[N] engagierte sich im Schülerrat."),
        ("Streitschlichter/in", "[N] übernimmt zuverlässig den Dienst als [Streitschlichter].", "[N] übernahm zuverlässig den Dienst als [Streitschlichter]."),
        ("Pausenhelfer/in", "[N] übernimmt zuverlässig den Dienst als [Pausenhelfer].", "[N] übernahm zuverlässig den Dienst als [Pausenhelfer]."),
        ("Busbegleiter/in", "[N] übernimmt zuverlässig den Dienst als [Busbegleiter].", "[N] übernahm zuverlässig den Dienst als [Busbegleiter]."),
        ("Tutor/in 5. Klassen", "[N] übernimmt zuverlässig die Aufgabe als [Tutor] für die 5. Klassen.", "[N] übernahm zuverlässig die Aufgabe als [Tutor] für die 5. Klassen."),
        ("Wettbewerb", "[N] vertritt die Schule beim …", "[N] vertrat die Schule beim …")
    ]

    /// JPW: AGs ohne Wertung.
    static func ag(_ name: String, art: ZeugnisArt) -> String {
        "[N] nahm im \(art.halbjahr) Halbjahr an der Arbeitsgemeinschaft \(name.isEmpty ? "…" : name) teil."
    }
}

// MARK: - Pflichtvermerke

struct Vermerk: Identifiable {
    let id: String
    let titel: String
    /// Präsens, Präteritum
    let text: (String, String)
    /// Wo der Vermerk im Zeugnis steht.
    let ort: String
}

enum Vermerke {
    static let alle: [Vermerk] = [
        Vermerk(id: "notenschutz.rs", titel: "Notenschutz Rechtschreibung",
                text: ("Auf die Bewertung der Rechtschreibleistung wurde verzichtet.", "Auf die Bewertung der Rechtschreibleistung wurde verzichtet."),
                ort: "Jgst. 5–7 im Feld Lernentwicklung, Jgst. 8/9 unter den Noten"),
        Vermerk(id: "notenschutz.ls", titel: "Notenschutz Lesen",
                text: ("Auf die Bewertung des Vorlesens wurde verzichtet.", "Auf die Bewertung des Vorlesens wurde verzichtet."),
                ort: "Jgst. 5–7 im Feld Lernentwicklung, Jgst. 8/9 unter den Noten"),
        Vermerk(id: "notenschutz.lrs", titel: "Notenschutz Lesen und Rechtschreibung",
                text: ("Auf die Bewertung der Rechtschreibleistung und des Vorlesens wurde verzichtet.",
                       "Auf die Bewertung der Rechtschreibleistung und des Vorlesens wurde verzichtet."),
                ort: "Jgst. 5–7 im Feld Lernentwicklung, Jgst. 8/9 unter den Noten"),
        Vermerk(id: "daz", titel: "Deutsch als Zweitsprache",
                text: ("[DS] wird innerhalb des regulären Deutschunterrichts nach dem Lehrplan Deutsch als Zweitsprache gefördert.",
                       "[DS] wurde innerhalb des regulären Deutschunterrichts nach dem Lehrplan Deutsch als Zweitsprache gefördert."),
                ort: "Zwischenzeugnis oben, Jahreszeugnis im Feld Deutsch – Wortlaut mit der JPW-Vorlage abgleichen"),
        Vermerk(id: "mniveau", titel: "M-Niveau",
                text: ("[VN] wird im Fach Englisch auf M-Niveau gefördert und im Fach Mathematik auf M-Niveau gefördert und benotet.",
                       "[VN] wurde im Fach Englisch auf M-Niveau gefördert und im Fach Mathematik auf M-Niveau gefördert und benotet."),
                ort: "Nur bei Berechtigung"),
        Vermerk(id: "il", titel: "Individueller Förderplan (i. L.)",
                text: ("Die Leistungen werden auf der Grundlage des individuellen Förderplans bewertet.",
                       "Die Leistungen wurden auf der Grundlage des individuellen Förderplans bewertet."),
                ort: "Bei „i. L.“ im Notenfeld – Wortlaut mit der JPW-Vorlage abgleichen"),
        Vermerk(id: "keineNote", titel: "Keine Note (fehlende Leistungsnachweise)",
                text: ("[Fach]: Wegen fehlender Leistungsnachweise kann keine Note erteilt werden.",
                       "[Fach]: Wegen fehlender Leistungsnachweise kann keine Note erteilt werden."),
                ort: "MSO § 18 Abs. 6"),
        Vermerk(id: "wahl", titel: "Wahlunterricht",
                text: ("[N] nimmt mit gutem Erfolg am Wahlunterricht [Fach] teil.", "[N] nahm mit gutem Erfolg am Wahlunterricht [Fach] teil."),
                ort: "Ohne ausreichenden Erfolg nicht erwähnen"),
        Vermerk(id: "vorruecken", titel: "Vorrücken",
                text: ("[VN] rückt in die nächste Jahrgangsstufe vor.", "[VN] rückt in die nächste Jahrgangsstufe vor."),
                ort: "Jahreszeugnis Jgst. 5–8, M-Zug 7–9"),
        Vermerk(id: "nichtVorruecken", titel: "Kein Vorrücken",
                text: ("[VN] rückt nicht in die nächste Jahrgangsstufe vor.", "[VN] rückt nicht in die nächste Jahrgangsstufe vor."),
                ort: "Jahreszeugnis"),
        Vermerk(id: "probe", titel: "Vorrücken auf Probe (M-Zug)",
                text: ("[DS] erhält die vorläufige Erlaubnis zum Besuch der Jahrgangsstufe ….", "[DS] erhält die vorläufige Erlaubnis zum Besuch der Jahrgangsstufe …."),
                ort: "MSO § 16 Abs. 2"),
        Vermerk(id: "berufsschule", titel: "Berufsschulpflicht",
                text: ("[er] ist zum Besuch der Berufsschule oder einer sie ersetzenden schulischen Einrichtung verpflichtet, sofern nicht freiwillig die Mittelschule besucht wird.",
                       "[er] ist zum Besuch der Berufsschule oder einer sie ersetzenden schulischen Einrichtung verpflichtet, sofern nicht freiwillig die Mittelschule besucht wird."),
                ort: "Jahreszeugnis Jgst. 9 ohne erfolgreichen Abschluss (MSO § 18 Abs. 8)"),
        Vermerk(id: "mzugAbschluss", titel: "Abschluss im M-Zug",
                text: ("Dieses Zeugnis schließt die Berechtigungen des erfolgreichen Abschlusses der Mittelschule ein.",
                       "Dieses Zeugnis schließt die Berechtigungen des erfolgreichen Abschlusses der Mittelschule ein."),
                ort: "Jahreszeugnis Jgst. 9 M-Zug (MSO § 19 Abs. 1)"),
        Vermerk(id: "projekt", titel: "Projektprüfung (M-Zug)",
                text: ("[DS] hat sich einer Projektprüfung unterzogen und folgende Note erzielt: …",
                       "[DS] hat sich einer Projektprüfung unterzogen und folgende Note erzielt: …"),
                ort: "Pflicht, wenn dadurch der Abschluss erreicht wird (MSO § 26 Abs. 2)"),
        Vermerk(id: "qualiNicht", titel: "Quali nicht bestanden",
                text: ("Im Fach … hat [er] sich einer besonderen Leistungsfeststellung unterzogen.",
                       "Im Fach … hat [er] sich einer besonderen Leistungsfeststellung unterzogen."),
                ort: "MSO § 26 Abs. 2")
    ]

    static func vermerk(_ id: String) -> Vermerk? { alle.first { $0.id == id } }
}

// MARK: - Text erzeugen

/// Setzt Platzhalter ein: Name, Pronomen und „der Schüler/die Schülerin“ wechseln ab.
struct ZeugnisSprache {
    enum G { case m, w, offen }
    let vorname: String
    let nachname: String
    let g: G

    init(_ s: Schueler) {
        vorname = s.vorname
        nachname = s.nachname
        switch s.geschlecht {
        case "männlich": g = .m
        case "weiblich": g = .w
        default: g = .offen
        }
    }

    private func wahl(_ m: String, _ w: String) -> String {
        switch g { case .m: return m; case .w: return w; case .offen: return "\(m)/\(w)" }
    }

    /// Text eines Feldes. Die erste Nennung ist immer der Vorname, danach wechseln Pronomen, Name und „der Schüler“.
    func setze(_ text: String) -> String {
        var zaehler = 0
        var out = ""
        var rest = Substring(text)
        while let r = rest.range(of: #"\[(N|D|er|ihm|ihn|sein|VN|DS|DSD)\]"#, options: .regularExpression) {
            out += rest[..<r.lowerBound]
            let token = String(rest[r].dropFirst().dropLast())
            var ersatz: String
            switch token {
            case "N", "D":
                let form = zaehler == 0 ? 0 : [1, 0, 2][(zaehler - 1) % 3]
                zaehler += 1
                let nom = token == "N"
                switch (form, g) {
                case (1, .m): ersatz = nom ? "er" : "ihm"
                case (1, .w): ersatz = nom ? "sie" : "ihr"
                case (2, .m): ersatz = nom ? "der Schüler" : "dem Schüler"
                case (2, .w): ersatz = nom ? "die Schülerin" : "der Schülerin"
                default: ersatz = vorname
                }
            case "er": ersatz = g == .offen ? vorname : wahl("er", "sie")
            case "ihm": ersatz = g == .offen ? vorname : wahl("ihm", "ihr")
            case "ihn": ersatz = g == .offen ? vorname : wahl("ihn", "sie")
            case "sein":
                // Endung (z. B. „e“ in „[sein]e“) gehört zum Possessivpronomen.
                let endung = String(rest[r.upperBound...].prefix { $0.isLetter })
                rest = rest[rest.index(r.upperBound, offsetBy: endung.count)...]
                ersatz = g == .offen ? "sein\(endung)/ihr\(endung)" : wahl("sein", "ihr") + endung
                out += Self.anfang(out) ? ersatz.prefix(1).uppercased() + ersatz.dropFirst() : ersatz
                continue
            case "VN": ersatz = "\(vorname) \(nachname)"
            case "DS": ersatz = wahl("der Schüler", "die Schülerin")
            default: ersatz = vorname
            }
            if Self.anfang(out) { ersatz = ersatz.prefix(1).uppercased() + ersatz.dropFirst() }
            out += ersatz
            rest = rest[r.upperBound...]
        }
        out += rest
        return out
    }

    /// Steht die Einfügestelle am Satzanfang?
    private static func anfang(_ s: String) -> Bool {
        let t = s.trimmingCharacters(in: .whitespaces)
        guard let l = t.last else { return true }
        return ".!?:".contains(l) && !t.hasSuffix("z. B.")
    }
}

extension ZeugnisEintrag {
    var praesens: Bool { art.praesens }

    /// Gewählter Baustein eines Teilbereichs.
    func baustein(_ tb: String, katalog: [String: (String, String)], eigene: [ZeugnisBaustein]) -> String? {
        guard let st = stufen[tb] else { return nil }
        if st.hasPrefix("e:"), let b = eigene.first(where: { $0.id.uuidString == st.dropFirst(2) }) {
            return b.text(praesens: praesens)
        }
        guard let k = katalog[st] else { return nil }
        return praesens ? k.0 : k.1
    }

    /// Rohtext (mit Platzhaltern) aus den gewählten Bausteinen.
    func rohtext(_ feld: String, eigene: [ZeugnisBaustein]) -> String {
        switch feld {
        case "sozial":
            return Bausteine.sozial.compactMap { baustein($0.id, katalog: $0.bausteine, eigene: eigene) }.joined(separator: " ")
        case "lav":
            return Bausteine.lernArbeit.compactMap { baustein($0.id, katalog: $0.bausteine, eigene: eigene) }.joined(separator: " ")
        default:
            guard feld.hasPrefix("f.") else { return "" }
            let fach = String(feld.dropFirst(2))
            var saetze: [String] = []
            if let ks = Bausteine.kompetenzen[fach] {
                for (i, k) in ks.enumerated() {
                    if let s = baustein(Bausteine.kompetenzID(fach, i), katalog: Bausteine.kompetenzSatz, eigene: eigene) {
                        saetze.append(s.replacingOccurrences(of: "{K}", with: "„\(Bausteine.kurz(k))“"))
                    }
                }
            }
            if let s = baustein(feld, katalog: Bausteine.fachSatz, eigene: eigene) {
                saetze.append(s.replacingOccurrences(of: "{F}", with: Zeugnis.fachName(fach)))
            }
            return saetze.joined(separator: " ")
        }
    }

    /// Fertiger Text eines Feldes (von Hand geändert oder aus Bausteinen).
    func text(_ feld: String, sprache: ZeugnisSprache, eigene: [ZeugnisBaustein]) -> String {
        if let t = texte[feld] { return t }
        return sprache.setze(rohtext(feld, eigene: eigene))
    }

    func istGeaendert(_ feld: String) -> Bool { texte[feld] != nil }
}

// MARK: - Fächer und Noten

enum Zeugnis {
    /// Fachname im Zeugnis (Religionslehre mit Bekenntnis in Klammern, Zeugnismuster Nr. 1.3).
    static func fachName(_ f: String) -> String {
        switch f {
        case "Katholische Religionslehre": return "Religionslehre (rk)"
        case "Evangelische Religionslehre": return "Religionslehre (ev)"
        case "Orthodoxe Religionslehre": return "Religionslehre (orth)"
        default: return f
        }
    }

    /// Reihenfolge wie im Zeugnismuster der Mittelschule.
    static let reihenfolge = [
        "Katholische Religionslehre", "Evangelische Religionslehre", "Orthodoxe Religionslehre", "Islamischer Unterricht", "Ethik",
        "Deutsch", "Deutsch als Zweitsprache", "Mathematik", "Englisch", "Informatik",
        "Wirtschaft und Beruf", "Natur und Technik", "Geschichte/Politik/Geographie",
        "Musik", "Kunst", "Sport", "Technik", "Wirtschaft und Kommunikation", "Ernährung und Soziales"
    ]
    static let wahlpflicht: Set<String> = ["Technik", "Wirtschaft und Kommunikation", "Ernährung und Soziales"]
    static let notenWahl = ["1", "2", "3", "4", "5", "6", "i. L.", "–"]

    static func sortiert(_ f: [String]) -> [String] {
        f.sorted { (reihenfolge.firstIndex(of: $0) ?? 900, $0) < (reihenfolge.firstIndex(of: $1) ?? 900, $1) }
    }

    static func notenWort(_ n: String) -> String {
        switch n {
        case "1": return "sehr gut"
        case "2": return "gut"
        case "3": return "befriedigend"
        case "4": return "ausreichend"
        case "5": return "mangelhaft"
        case "6": return "ungenügend"
        default: return n
        }
    }

    /// Notenvorschlag aus dem Schnitt (x,50 bleibt der Lehrkraft überlassen).
    static func vorschlag(_ schnitt: Double?) -> String? {
        guard let s = schnitt else { return nil }
        return String(min(6, max(1, Int((s + 0.4999).rounded(.down)))))
    }
}

extension SyncStore {
    var zeugnisVorgaben: ZeugnisVorgaben { doc.einstellungen.zeugnis ?? ZeugnisVorgaben() }

    func setzeZeugnisVorgaben(_ v: ZeugnisVorgaben) {
        aendern { d in d.einstellungen.zeugnis = v; d.einstellungen.geaendert = Date() }
    }

    func zeugnisDatum(_ art: ZeugnisArt) -> Date {
        zeugnisVorgaben.datum[art.rawValue].map(Tag.parse) ?? ZeugnisTermine.standardDatum(art)
    }

    var eigeneBausteine: [ZeugnisBaustein] { doc.zeugnisBausteine.aktiv }

    /// Vermerk im (ggf. eigenen) Wortlaut.
    func vermerkText(_ v: Vermerk, praesens: Bool) -> String {
        if let e = eigeneBausteine.first(where: { $0.teilbereich == "vermerk." + v.id }) { return e.text(praesens: praesens) }
        return praesens ? v.text.0 : v.text.1
    }

    func zeugnis(klasse: UUID, schueler: UUID, art: ZeugnisArt) -> ZeugnisEintrag {
        let sj = ZeugnisTermine.schuljahr
        return doc.zeugnisse.aktiv.first { $0.schueler == schueler && $0.art == art && $0.schuljahr == sj }
            ?? ZeugnisEintrag(klasse: klasse, schueler: schueler, schuljahr: sj, art: art)
    }

    /// Fächer im Zeugnis: alle Fächer mit Noten in der Klasse plus zusätzlich aufgenommene.
    func zeugnisFaecher(_ e: ZeugnisEintrag) -> [String] {
        var f = Set(notenFaecher(klasse: e.klasse))
        f.formUnion(e.faecher ?? [])
        f.formUnion(e.noten.keys)
        f.subtract(e.ohneFaecher ?? [])
        f.subtract(Faecher.ohneNoten)
        f.remove("Klassenrat")
        return Zeugnis.sortiert(Array(f))
    }

    /// Schnitt aus der Notenverwaltung.
    func zeugnisSchnitt(klasse: Klasse, fach: String, schueler: Schueler) -> Double? {
        NotenTabelle(store: self, klasse: klasse, fach: fach).schnitt(schueler)
    }

    /// Note im Zeugnis: eingetragen oder Vorschlag aus der Notenverwaltung.
    func zeugnisNote(_ e: ZeugnisEintrag, fach: String, klasse: Klasse, schueler: Schueler) -> String? {
        e.noten[fach] ?? Zeugnis.vorschlag(zeugnisSchnitt(klasse: klasse, fach: fach, schueler: schueler))
    }
}

// MARK: - Berechnungen (MSO §§ 15, 19, 25)

struct Berechnung {
    var ergebnis: Bool?
    var titel: String
    var weg: [String]
}

enum ZeugnisRechner {
    static func zahl(_ d: Double, stellen: Int = 2) -> String {
        d.formatted(.number.precision(.fractionLength(stellen)).locale(Locale(identifier: "de_DE")))
    }

    /// Vorrückungsfächer: alle Pflicht- und Wahlpflichtfächer außer Sport, nur mit Ziffernnote.
    static func vorrueckungsNoten(_ noten: [String: String]) -> [(String, Int)] {
        Zeugnis.sortiert(Array(noten.keys)).compactMap { f in
            guard f != "Sport", let n = Int(noten[f] ?? "") else { return nil }
            return (f, n)
        }
    }

    /// „mehr als drei Fächer schlechter als 4; Note 6 zählt wie zweimal Note 5“
    static func unter4(_ n: [(String, Int)]) -> Int { n.reduce(0) { $0 + ($1.1 == 5 ? 1 : $1.1 == 6 ? 2 : 0) } }

    /// Regelklasse Jgst. 5–8 (MSO § 15 Abs. 2) bzw. erfolgreicher Abschluss Jgst. 9 (§ 19).
    static func regelklasse(_ noten: [String: String], jahrgang: Int, projekt: Int?) -> Berechnung {
        let n = vorrueckungsNoten(noten)
        let abschluss = jahrgang >= 9
        let titel = abschluss ? "Erfolgreicher Abschluss (MSO § 19)" : "Vorrücken Regelklasse (MSO § 15 Abs. 2)"
        guard !n.isEmpty else { return Berechnung(ergebnis: nil, titel: titel, weg: ["Noch keine Noten in Vorrückungsfächern."]) }
        func pruefe(_ n: [(String, Int)]) -> (Bool, [String]) {
            let summe = n.reduce(0) { $0 + $1.1 }
            let schnitt = Double(summe) / Double(n.count)
            let u = unter4(n)
            let okSchnitt = schnitt <= 4.0 + 1e-9
            let okZahl = u <= 3
            return (okSchnitt && okZahl, [
                n.map { "\(Zeugnis.fachName($0.0)) \($0.1)" }.joined(separator: " · "),
                "Summe \(summe) : \(n.count) Fächer = Ø \(zahl(schnitt)) → \(okSchnitt ? "mindestens 4,00 ✓" : "schlechter als 4,00 ✗")",
                "Fächer schlechter als 4 (6 zählt doppelt): \(u) → \(okZahl ? "höchstens drei ✓" : "mehr als drei ✗")"
            ])
        }
        var (ok, weg) = pruefe(n)
        weg.insert("Vorrückungsfächer: alle Pflicht- und Wahlpflichtfächer außer Sport.", at: 0)
        if abschluss, !ok, let p = projekt {
            let (ok2, weg2) = pruefe(n + [("Projektprüfung", p)])
            weg.append("Mit Projektprüfung als zusätzlichem Vorrückungsfach:")
            weg += weg2.dropFirst()
            ok = ok2
        }
        weg.append(ok ? (abschluss ? "→ Erfolgreicher Abschluss erreicht." : "→ Vorrücken erreicht.")
                      : (abschluss ? "→ Erfolgreicher Abschluss nicht erreicht: Jahreszeugnis mit Berufsschulpflicht-Vermerk."
                                   : "→ Vorrücken in der Regel nicht erreicht."))
        return Berechnung(ergebnis: ok, titel: titel, weg: weg)
    }

    /// M-Zug Jgst. 7–9 (MSO § 15 Abs. 4) mit Hinweis auf Notenausgleich.
    static func mZug(_ noten: [String: String]) -> Berechnung {
        let n = vorrueckungsNoten(noten)
        let titel = "Vorrücken M-Zug (MSO § 15 Abs. 4)"
        guard !n.isEmpty else { return Berechnung(ergebnis: nil, titel: titel, weg: ["Noch keine Noten in Vorrückungsfächern."]) }
        let sechs = n.filter { $0.1 == 6 }.count, fuenf = n.filter { $0.1 == 5 }.count
        var weg = [n.map { "\(Zeugnis.fachName($0.0)) \($0.1)" }.joined(separator: " · "),
                   "Note 6: \(sechs) · Note 5: \(fuenf)"]
        if sechs == 0 && fuenf <= 1 {
            weg.append("→ Vorrücken erreicht.")
            return Berechnung(ergebnis: true, titel: titel, weg: weg)
        }
        let ausgleichbar = (sechs == 0 && fuenf <= 2) || (sechs == 1 && fuenf == 0)
        let d6 = n.contains { $0.0 == "Deutsch" && $0.1 == 6 }
        let gute = n.filter { $0.1 <= 3 }.map(\.1)
        let hatAusgleich = gute.contains(1) || gute.filter { $0 <= 2 }.count >= 2 || gute.count >= 3
        if ausgleichbar && !d6 && hatAusgleich {
            weg.append("Notenausgleich möglich: eine 1, zwei 2 oder drei 3 vorhanden. Die Lehrerkonferenz entscheidet; ausgeschlossen bei ungenügender Mitarbeit.")
        } else {
            weg.append(d6 ? "Kein Notenausgleich: Note 6 in Deutsch." : "Kein Notenausgleich möglich.")
        }
        weg.append("→ Vorrücken in der Regel nicht erreicht.")
        return Berechnung(ergebnis: false, titel: titel, weg: weg)
    }

    static func berechne(_ e: ZeugnisEintrag, klasse: Klasse, noten: [String: String]) -> Berechnung {
        let j = klasse.jahrgang ?? 5
        if klasse.istMZug && j >= 7 { return mZug(noten) }
        return regelklasse(noten, jahrgang: j, projekt: e.projektNote)
    }

    /// Vorschlag für die Gefährdung im Zwischenzeugnis.
    static func gefaehrdungVorschlag(_ b: Berechnung, noten: [String: String]) -> Gefaehrdung {
        guard let ok = b.ergebnis else { return .keine }
        if !ok {
            let n = vorrueckungsNoten(noten)
            let schnitt = Double(n.reduce(0) { $0 + $1.1 }) / Double(max(n.count, 1))
            return schnitt > 4.3 || unter4(n) > 4 ? .sehr : .gefaehrdet
        }
        let n = vorrueckungsNoten(noten)
        let schnitt = Double(n.reduce(0) { $0 + $1.1 }) / Double(max(n.count, 1))
        return schnitt > 3.75 || unter4(n) == 3 ? .beiAbsinken : .keine
    }
}

extension Klasse {
    /// M-Zug: Klassenname beginnt mit „M“ (z. B. „M7“, „M9a“).
    var istMZug: Bool { name.trimmingCharacters(in: .whitespaces).uppercased().hasPrefix("M") }
}

// MARK: - Prüfungen beim Korrekturlesen

enum ZeugnisPruefung {
    /// Formulierungen, die nicht ins Zeugnis gehören (Diagnosen, Nachteilsausgleich, Codes).
    static let tabu = ["Nachteilsausgleich", "LRS", "Legasthenie", "Dyskalkulie", "ADHS", "ADS", "Autismus", "Förderbedarf",
                       "Diagnose", "Therapie", "Medikament", "bemühte sich", "bemüht sich", "im Rahmen seiner Möglichkeiten",
                       "im Rahmen ihrer Möglichkeiten", "Fehltage", "unentschuldigt"]
    /// Jgst. 8/9: nichts, was den Berufseinstieg erschwert.
    static let beruf = ["unpünktlich", "Verweis", "Ordnungsmaßnahme", "Schulausschluss", "aggressiv", "faul", "frech", "respektlos"]

    static func warnungen(_ e: ZeugnisEintrag, texte: [String], noten: [String: String], schueler: Schueler, klasse: Klasse) -> [String] {
        var w: [String] = []
        let alles = texte.joined(separator: " ")
        for t in tabu where alles.localizedCaseInsensitiveContains(t) {
            w.append("„\(t)“ gehört nicht ins Zeugnis (keine Diagnosen, kein Nachteilsausgleich, keine doppeldeutigen Formulierungen).")
        }
        if (klasse.jahrgang ?? 0) >= 8 {
            for t in beruf where alles.localizedCaseInsensitiveContains(t) {
                w.append("Jgst. 8/9: „\(t)“ kann den Übertritt ins Berufsleben erschweren (MSO § 18 Abs. 2).")
            }
        }
        if alles.contains("[") || alles.contains("…") { w.append("Im Text steht noch ein Platzhalter ([…] oder …).") }
        if schueler.geschlecht == nil || schueler.geschlecht == "divers" {
            w.append("Ohne Angabe männlich/weiblich verwendet der Text nur den Vornamen bzw. „er/sie“. Geschlecht in den Schülerdaten ergänzen oder Text anpassen.")
        }
        if schueler.notenaussetzung == true, !alles.contains("Auf die Bewertung") {
            w.append("Laut Schülerdaten Notenschutz (\(schueler.teilleistung?.rawValue ?? "")) – Vermerk fehlt noch.")
        }
        if schueler.foerderbedarf == true, !noten.values.contains("i. L."), !alles.contains("Förderplan") {
            w.append("Sonderpädagogischer Förderbedarf: Bei „i. L.“ den Satz zum individuellen Förderplan einfügen.")
        }
        // Stufe und Note sollen zusammenpassen.
        for (fach, ks) in Bausteine.kompetenzen {
            guard let n = Int(noten[fach] ?? "") else { continue }
            let st = ks.indices.compactMap { e.stufen[Bausteine.kompetenzID(fach, $0)] }.compactMap { Bausteine.stufen.firstIndex(of: $0) }
            guard !st.isEmpty else { continue }
            let mittel = Double(st.map { min($0 + 1, 5) }.reduce(0, +)) / Double(st.count)
            if abs(mittel - Double(n)) >= 2 {
                w.append("\(fach): Note \(n) und Texte (Stufe Ø \(ZeugnisRechner.zahl(mittel, stellen: 1))) passen nicht gut zusammen.")
            }
        }
        if e.art == .leg, (e.ziele ?? []).filter({ !$0.ziel.isEmpty }).count > 3 {
            w.append("Höchstens drei Ziele vereinbaren.")
        }
        return w
    }
}

// MARK: - Quali (MSO §§ 23–26)

struct QualiEintrag: SyncRecord {
    var id = UUID()
    var klasse: UUID
    var schueler: UUID
    var schuljahr: String
    var dJFN: Int? = nil, dP: Int? = nil, dM: Int? = nil
    var mJFN: Int? = nil, mP: Int? = nil, mM: Int? = nil
    /// „Englisch“, „Natur und Technik“ oder „Geschichte/Politik/Geographie“
    var drittes: String = "Englisch"
    var drJFN: Int? = nil, drP: Int? = nil, drMuendl: Int? = nil
    /// Religionslehre, Ethik, Sport, Musik, Kunst, Informatik …
    var viertes: String = "Sport"
    var viJFN: Int? = nil, viP: Int? = nil
    var projekt: Int? = nil
    var wib: Int? = nil
    var wpf: Int? = nil
    var geaendert = Date()
    var geloescht = false
}

enum QualiRechner {
    static let dritteFaecher = ["Englisch", "Natur und Technik", "Geschichte/Politik/Geographie"]
    static let vierteFaecher = ["Katholische Religionslehre", "Evangelische Religionslehre", "Ethik", "Islamischer Unterricht",
                                "Sport", "Musik", "Kunst", "Informatik"]

    /// Prüfungsnote mit zusätzlicher mündlicher Prüfung (schriftlich : mündlich = 2 : 1).
    static func pruefung(_ s: Int?, _ m: Int?) -> Double? {
        guard let s else { return nil }
        guard let m else { return Double(s) }
        return Double(2 * s + m) / 3
    }

    /// Zweite Nachkommastelle bleibt unberücksichtigt (3,08 → 3,0).
    static func abschneiden(_ x: Double) -> Double { (x * 10 + 1e-9).rounded(.down) / 10 }

    static func berechne(_ q: QualiEintrag) -> Berechnung {
        var weg: [String] = []
        var summe = 0.0
        var fehlt: [String] = []
        func z(_ d: Double) -> String { ZeugnisRechner.zahl(d, stellen: d == d.rounded() ? 0 : 2) }

        if let j = q.dJFN, let p = pruefung(q.dP, q.dM) {
            summe += Double(2 * j) + 2 * p
            weg.append("Deutsch: JFN \(j) × 2 + Prüfung \(z(p)) × 2 = \(z(Double(2 * j) + 2 * p))")
        } else { fehlt.append("Deutsch") }
        if let j = q.mJFN, let p = pruefung(q.mP, q.mM) {
            summe += Double(2 * j) + 2 * p
            weg.append("Mathematik: JFN \(j) × 2 + Prüfung \(z(p)) × 2 = \(z(Double(2 * j) + 2 * p))")
        } else { fehlt.append("Mathematik") }
        if q.drittes == "Englisch" {
            if let j = q.drJFN, let s = q.drP, let m = q.drMuendl {
                summe += Double(2 * j + s + m)
                weg.append("Englisch: JFN \(j) × 2 + schriftlich \(s) + mündlich \(m) = \(2 * j + s + m)")
            } else { fehlt.append("Englisch") }
        } else if let j = q.drJFN, let p = q.drP {
            summe += Double(2 * j + 2 * p)
            weg.append("\(q.drittes): JFN \(j) × 2 + Prüfung \(p) × 2 = \(2 * j + 2 * p)")
        } else { fehlt.append(q.drittes) }
        if let j = q.viJFN, let p = q.viP {
            summe += Double(j + p)
            weg.append("\(Zeugnis.fachName(q.viertes)): JFN \(j) + Prüfung \(p) = \(j + p)")
        } else { fehlt.append(Zeugnis.fachName(q.viertes)) }
        if let p = q.projekt { summe += Double(2 * p); weg.append("Projektprüfung: \(p) × 2 = \(2 * p)") } else { fehlt.append("Projektprüfung") }
        if let w = q.wib { summe += Double(w); weg.append("JFN Wirtschaft und Beruf: \(w)") } else { fehlt.append("Wirtschaft und Beruf") }
        if let w = q.wpf { summe += Double(w); weg.append("JFN berufsorientierendes Wahlpflichtfach: \(w)") } else { fehlt.append("Wahlpflichtfach") }

        let titel = "Gesamtbewertung Quali (MSO § 25 Abs. 6)"
        guard fehlt.isEmpty else {
            return Berechnung(ergebnis: nil, titel: titel, weg: weg + ["Es fehlen noch: " + fehlt.joined(separator: ", ")])
        }
        let wert = summe / 18
        let ab = abschneiden(wert)
        let ok = ab <= 3.0 + 1e-9
        weg.append("Summe \(z(summe)) : 18 = \(ZeugnisRechner.zahl(wert)) → \(ZeugnisRechner.zahl(ab, stellen: 1)) (zweite Nachkommastelle entfällt)")
        weg.append(ok ? "→ Bestanden (mindestens 3,0)." : "→ Nicht bestanden (schlechter als 3,0).")
        if !ok { weg += zusatz(q) }
        return Berechnung(ergebnis: ok, titel: titel, weg: weg)
    }

    /// Welche zusätzliche mündliche Prüfung in Deutsch oder Mathematik noch reichen würde.
    static func zusatz(_ q: QualiEintrag) -> [String] {
        var tipps: [String] = []
        for fach in ["Deutsch", "Mathematik"] {
            for m in 1...6 {
                var t = q
                if fach == "Deutsch" { guard q.dM == nil else { break }; t.dM = m } else { guard q.mM == nil else { break }; t.mM = m }
                if berechne(t).ergebnis == true {
                    tipps.append("Mit zusätzlicher mündlicher Prüfung in \(fach) wäre mit Note \(m) oder besser bestanden.")
                    break
                }
            }
        }
        return tipps.isEmpty ? ["Eine zusätzliche mündliche Prüfung in Deutsch oder Mathematik allein reicht nicht."] : tipps
    }

    /// Gesamtnoten der Prüfungsfächer (JFN und Prüfung gleich gewichtet) für das Quali-Zeugnis.
    static func gesamtnoten(_ q: QualiEintrag) -> [(String, Double)] {
        var g: [(String, Double)] = []
        if let j = q.dJFN, let p = pruefung(q.dP, q.dM) { g.append(("Deutsch", (Double(j) + p) / 2)) }
        if let j = q.mJFN, let p = pruefung(q.mP, q.mM) { g.append(("Mathematik", (Double(j) + p) / 2)) }
        if q.drittes == "Englisch", let j = q.drJFN, let s = q.drP, let m = q.drMuendl {
            g.append(("Englisch", Double(2 * j + s + m) / 4))
        } else if q.drittes != "Englisch", let j = q.drJFN, let p = q.drP { g.append((q.drittes, Double(j + p) / 2)) }
        if let j = q.viJFN, let p = q.viP { g.append((Zeugnis.fachName(q.viertes), Double(j + p) / 2)) }
        return g
    }
}
