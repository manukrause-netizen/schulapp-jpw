import SwiftUI

/// Spruch des Tages für die Übersicht: Sprüche von Sportlerinnen und Sportlern (mit Quelle) oder Witze.
/// Nur bekannte, gut belegte Zitate (englische in deutscher Übersetzung). Im Zweifel lieber weglassen.
enum Zitate {
    struct Zitat: Hashable {
        let text: String
        let von: String?
    }

    static let alle: [Zitat] = [
        .init(text: "Ich habe in meiner Karriere mehr als 9000 Würfe verfehlt und fast 300 Spiele verloren. 26-mal sollte ich den entscheidenden Wurf machen – und habe daneben geworfen. Ich bin immer wieder gescheitert. Und genau deshalb habe ich Erfolg.", von: "Michael Jordan, Basketball (Nike-Werbespot, 1997)"),
        .init(text: "Talent gewinnt Spiele, aber Teamwork und Köpfchen gewinnen Meisterschaften.", von: "Michael Jordan, Basketball (Buch „I Can't Accept Not Trying“, 1994)"),
        .init(text: "Ich bin alles Schritt für Schritt angegangen.", von: "Michael Jordan, Basketball (Buch „I Can't Accept Not Trying“, 1994)"),
        .init(text: "Ich jage der Perfektion hinterher.", von: "Kobe Bryant, Basketball (2000)"),
        .init(text: "Du verfehlst hundert Prozent der Schüsse, die du nicht abgibst.", von: "Wayne Gretzky, Eishockey (1983)"),
        .init(text: "Ich laufe dahin, wo der Puck hinkommt – nicht dahin, wo er gerade war.", von: "Wayne Gretzky, Eishockey"),
        .init(text: "Schwebe wie ein Schmetterling, stich wie eine Biene.", von: "Muhammad Ali, Boxen (1964)"),
        .init(text: "Ich bin der Größte!", von: "Muhammad Ali, Boxen (1964)"),
        .init(text: "Ich bin so schnell: Gestern Abend habe ich im Hotel das Licht ausgeknipst und lag im Bett, bevor es dunkel war.", von: "Muhammad Ali, Boxen (1974)"),
        .init(text: "Talent ohne harte Arbeit ist nichts.", von: "Cristiano Ronaldo, Fußball"),
        .init(text: "Sei Wasser, mein Freund.", von: "Bruce Lee, Kampfkunst (1971)"),
        .init(text: "Man kann nichts eine Grenze setzen. Je mehr du träumst, desto weiter kommst du.", von: "Michael Phelps, Schwimmen (2008)"),
        .init(text: "Kein Mensch ist begrenzt.", von: "Eliud Kipchoge, Marathon (2019)"),
        .init(text: "Nur die Disziplinierten sind im Leben wirklich frei.", von: "Eliud Kipchoge, Marathon"),
        .init(text: "Ich bin nicht der nächste Usain Bolt oder Michael Phelps. Ich bin die erste Simone Biles.", von: "Simone Biles, Turnen (2016)"),
        .init(text: "Mühelos ist ein Mythos.", von: "Roger Federer, Tennis (Rede in Dartmouth, 2024)"),
        .init(text: "Es ist nur ein Punkt.", von: "Roger Federer, Tennis (Rede in Dartmouth, 2024)"),
        .init(text: "Ich habe fast 80 Prozent meiner Spiele gewonnen – aber nur 54 Prozent der Punkte.", von: "Roger Federer, Tennis (Rede in Dartmouth, 2024)"),
        .init(text: "Es ist nicht vorbei, bis es vorbei ist.", von: "Yogi Berra, Baseball (1973)"),
        .init(text: "Wenn du an eine Weggabelung kommst, nimm sie.", von: "Yogi Berra, Baseball"),
        .init(text: "Lass mich in Ruhe, ich weiß, was ich tue.", von: "Kimi Räikkönen, Formel 1 (Funkspruch, Abu Dhabi 2012)"),
        .init(text: "Weiter, immer weiter!", von: "Oliver Kahn, Fußball"),
        .init(text: "Geht's raus und spielt's Fußball!", von: "Franz Beckenbauer, Fußball (WM 1990)"),
        .init(text: "Schau'n mer mal.", von: "Franz Beckenbauer, Fußball"),
        .init(text: "Der Ball ist rund, und ein Spiel dauert 90 Minuten.", von: "Sepp Herberger, Fußball"),
        .init(text: "Nach dem Spiel ist vor dem Spiel.", von: "Sepp Herberger, Fußball"),
        .init(text: "Der nächste Gegner ist immer der schwerste.", von: "Sepp Herberger, Fußball"),
        .init(text: "Das Runde muss ins Eckige.", von: "Sepp Herberger, Fußball"),
        .init(text: "Grau is' alle Theorie – entscheidend is' auf'm Platz.", von: "Adi Preißler, Fußball"),
        .init(text: "Fußball ist ein einfaches Spiel: 22 Männer jagen 90 Minuten einem Ball nach, und am Ende gewinnen immer die Deutschen.", von: "Gary Lineker, Fußball (1990)"),
        .init(text: "Fußball ist wie Schach – nur ohne Würfel.", von: "Lukas Podolski, Fußball"),
        .init(text: "So ist Fußball. Manchmal gewinnt der Bessere.", von: "Lukas Podolski, Fußball"),
        .init(text: "Jetzt müssen wir die Köpfe hochkrempeln. Und die Ärmel natürlich auch.", von: "Lukas Podolski, Fußball"),
        .init(text: "Mal verliert man und mal gewinnen die anderen.", von: "Otto Rehhagel, Fußballtrainer"),
        .init(text: "Modern spielt, wer gewinnt.", von: "Otto Rehhagel, Fußballtrainer"),
        .init(text: "Lebbe geht weider.", von: "Dragoslav Stepanović, Fußballtrainer (1992)"),
        .init(text: "Die Null muss stehen.", von: "Huub Stevens, Fußballtrainer"),
        .init(text: "Ein Tag ohne Fußball ist ein verlorener Tag.", von: "Ernst Happel, Fußballtrainer"),
        .init(text: "Erst hatten wir kein Glück, und dann kam auch noch Pech dazu.", von: "Jürgen Wegmann, Fußball"),
        .init(text: "Jede Seite hat zwei Medaillen.", von: "Mario Basler, Fußball"),
        .init(text: "Wir dürfen jetzt nur nicht den Sand in den Kopf stecken.", von: "Lothar Matthäus, Fußball"),
        .init(text: "I look not back, I look in front.", von: "Lothar Matthäus, Fußball"),
        .init(text: "I hope we have a little bit lucky.", von: "Lothar Matthäus, Fußball"),
        .init(text: "Ein Drittel? Nee, ich will mindestens ein Viertel!", von: "Horst Szymaniak, Fußball"),
        .init(text: "Manni Bananenflanke, ich Kopf – Tor!", von: "Horst Hrubesch, Fußball"),
        .init(text: "In der Schule gab's für mich Höhen und Tiefen. Die Höhen waren der Fußball.", von: "Thomas Häßler, Fußball"),
        .init(text: "Ich bin ein Raumdeuter.", von: "Thomas Müller, Fußball (2011)"),
        .init(text: "Zeig der Welt, dass du besser bist als Messi!", von: "Joachim Löw zu Mario Götze, Fußball (WM-Finale 2014)"),
        .init(text: "Ich bin der Normale.", von: "Jürgen Klopp, Fußballtrainer (Liverpool, 2015)"),
        .init(text: "Wir müssen von Zweiflern zu Gläubigen werden.", von: "Jürgen Klopp, Fußballtrainer (Liverpool, 2015)"),
        .init(text: "Jeder Nachteil hat seinen Vorteil.", von: "Johan Cruyff, Fußball"),
        .init(text: "Manche Leute glauben, Fußball sei eine Frage von Leben und Tod. Ich kann Ihnen versichern: Er ist viel, viel wichtiger.", von: "Bill Shankly, Fußballtrainer (1981)"),
        .init(text: "Ich habe fertig!", von: "Giovanni Trapattoni, Fußballtrainer (1998)"),
    ]

    /// Kindgerechte Witze (Witz des Tages), ohne Quelle.
    static let witze: [Zitat] = [
        .init(text: "Lehrerin: „Nenne mir fünf Tiere aus Afrika!“ – Tim: „Vier Elefanten und ein Löwe.“", von: nil),
        .init(text: "„Mama, ich habe heute in der Schule etwas Gutes getan!“ – „Was denn?“ – „Ich habe dem Lehrer erklärt, was er nicht weiß: meine Hausaufgaben.“", von: nil),
        .init(text: "Lehrer: „Warum hast du deine Hausaufgaben nicht gemacht?“ – Schüler: „Ich wollte Strom sparen.“", von: nil),
        .init(text: "Was ist grün und klopft an die Tür? – Ein Klopfsalat.", von: nil),
        .init(text: "Was macht ein Pirat am Computer? – Er drückt die Enter-Taste.", von: nil),
        .init(text: "Treffen sich zwei Kerzen. Sagt die eine: „Ist Wasser eigentlich gefährlich?“ – Die andere: „Davon kannst du ausgehen.“", von: nil),
        .init(text: "Warum können Geister so schlecht lügen? – Weil man durch sie hindurchsieht.", von: nil),
        .init(text: "Was sitzt in der Schule und macht „Muh“? – Die Kuhrektorin.", von: nil),
        .init(text: "Lehrer: „Was ist die Mehrzahl von Baum?“ – Schüler: „Wald!“", von: nil),
        .init(text: "Was ist ein Keks unter einem Baum? – Ein schattiges Plätzchen.", von: nil),
        .init(text: "Wie nennt man einen Bumerang, der nicht zurückkommt? – Stock.", von: nil),
        .init(text: "Lehrerin: „Wenn ich sage ‚Ich bin schön‘ – welche Zeit ist das?“ – Schüler: „Vergangenheit!“", von: nil),
        .init(text: "Warum nehmen Fische kein Handy mit ins Wasser? – Weil sie Angst vor dem Netz haben.", von: nil),
        .init(text: "Was ist orange und geht über die Berge? – Eine Wanderine.", von: nil),
        .init(text: "Zwei Zahlen treffen sich. Sagt die Null zur Acht: „Schicker Gürtel!“", von: nil),
        .init(text: "Was ist rot und schlecht für die Zähne? – Ein Ziegelstein.", von: nil),
        .init(text: "„Herr Doktor, ich fühle mich so unsichtbar!“ – „Der Nächste, bitte!“", von: nil),
        .init(text: "Warum war das Mathebuch so traurig? – Es hatte zu viele Probleme.", von: nil),
        .init(text: "Lehrer: „Wer kann mir sagen, wo Ostern liegt?“ – Schüler: „Im April!“", von: nil),
        .init(text: "Wie heißt der Bruder von Elvis? – Zwölfis.", von: nil),
        .init(text: "Was macht eine Wolke mit Juckreiz? – Sie fliegt zum Wolkenkratzer.", von: nil),
        .init(text: "Was liegt am Strand und spricht undeutlich? – Eine Nuschel.", von: nil),
        .init(text: "Warum stehen Störche auf einem Bein? – Weil sie sonst umfallen würden, wenn sie auch das andere hochnehmen.", von: nil),
        .init(text: "Wie nennt man ein Schaf ohne Beine? – Wolke.", von: nil),
        .init(text: "Lehrerin: „Paul, du bist schon wieder zu spät!“ – Paul: „Sie haben doch gesagt, es ist nie zu spät zum Lernen!“", von: nil),
        .init(text: "Was ist braun, klebrig und läuft durch die Wüste? – Ein Karamel.", von: nil),
        .init(text: "Fragt der Lehrer: „Was ist flüssiger als Wasser?“ – Schüler: „Die Hausaufgaben, die sind überflüssig!“", von: nil),
        .init(text: "Was sagt der große Stift zum kleinen Stift? – „Wachsmalstift!“", von: nil),
        .init(text: "Wie nennt man ein verschwundenes Rind? – Oxford.", von: nil),
        .init(text: "Was ist ein Schwein mit drei Augen? – Ein Schweiiin.", von: nil),
        .init(text: "„Papa, kannst du im Dunkeln schreiben?“ – „Ich glaube schon.“ – „Super, dann unterschreib bitte mein Zeugnis, ich mache das Licht aus.“", von: nil),
        .init(text: "Was macht ein Mathelehrer im Garten? – Wurzeln ziehen.", von: nil),
        .init(text: "Was ist grün und rennt durch den Wald? – Ein Rudel Gurken.", von: nil),
        .init(text: "Was ist der Lieblingssport von Katzen? – Mausball.", von: nil),
        .init(text: "Lehrer: „Warum kommst du zu spät?“ – Schüler: „Wegen des Schilds: ‚Schule – bitte langsam fahren!‘“", von: nil),
        .init(text: "Wie heißt die Frau von Hulk? – Hulda.", von: nil),
        .init(text: "Was ist weiß und stört beim Essen? – Eine Lawine.", von: nil),
        .init(text: "Was steht auf dem Grabstein eines Mathelehrers? – Damit hat er nicht gerechnet.", von: nil),
        .init(text: "Wie nennt man einen Schneemann im Sommer? – Pfütze.", von: nil),
        .init(text: "Treffen sich zwei Magneten. Sagt der eine: „Was soll ich heute bloß anziehen?“", von: nil),
        .init(text: "Was ist das Lieblingsfach von Schlangen? – Zischkunde.", von: nil),
        .init(text: "Warum können Seeräuber keinen Kreis berechnen? – Weil sie Pi raten.", von: nil),
        .init(text: "Lehrerin: „Nenne mir ein Wort mit vielen Buchstaben!“ – Schüler: „Briefkasten!“", von: nil),
        .init(text: "Warum hat der Computer Fieber? – Er hat sich einen Virus eingefangen.", von: nil),
        .init(text: "Warum fliegen Vögel im Winter nach Süden? – Weil es zu Fuß zu weit ist.", von: nil),
        .init(text: "Was trinken Ziegen am liebsten? – Meckerlade.", von: nil),
        .init(text: "Was ist das Gegenteil von Reformhaus? – Reh hinterm Haus.", von: nil),
        .init(text: "Lehrer: „Ich hoffe, ich habe dich nicht beim Abschreiben gesehen!“ – Schüler: „Das hoffe ich auch.“", von: nil),
        .init(text: "Was macht ein Clown im Büro? – Faxen.", von: nil),
        .init(text: "Warum gehen Ameisen nicht in die Kirche? – Weil sie Insekten sind.", von: nil),
        .init(text: "Was ist ein Cowboy ohne Pferd? – Ein Sattelschlepper.", von: nil),
        .init(text: "Welcher Bus fährt über den Ozean? – Kolumbus.", von: nil),
        .init(text: "Lehrer: „Wenn du fünf Äpfel hast und ich nehme dir zwei weg – was hast du dann?“ – Schüler: „Streit!“", von: nil),
    ]

    /// Spruch des Tages: wechselt einmal täglich um Mitternacht, in fester, gemischter Reihenfolge.
    static func spruch(art: SpruchArt, am datum: Date = Date()) -> Zitat {
        let liste = art == .witz ? witze : alle
        let kal = Calendar.current
        let tag = kal.dateComponents([.day], from: kal.startOfDay(for: Date(timeIntervalSince1970: 0)),
                                     to: kal.startOfDay(for: datum)).day ?? 0
        // Fester „Mischfaktor“ (teilerfremd zur Anzahl), damit aufeinanderfolgende Tage nicht nebeneinanderliegende Sprüche zeigen.
        let n = liste.count
        var faktor = 37
        while gcd(faktor, n) != 1 { faktor += 1 }
        return liste[((tag * faktor) % n + n) % n]
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
}

/// Wahl in den Einstellungen: Sportlerspruch oder Witz des Tages.
enum SpruchArt: String, CaseIterable, Identifiable {
    case sport, witz
    static let schluessel = "spruchArt"
    var id: String { rawValue }
    var titel: String { self == .sport ? "Sportlerspruch" : "Witz des Tages" }
    var symbol: String { self == .sport ? "figure.run" : "face.smiling" }
}

/// Kachel mit dem Spruch des Tages (Sportlerspruch oder Witz, je nach Einstellung).
struct ZitatKachel: View {
    @AppStorage(SpruchArt.schluessel) private var art: SpruchArt = .sport

    var body: some View {
        // Prüft jede Minute, ob ein neuer Tag begonnen hat; der Spruch selbst wechselt nur täglich.
        TimelineView(.everyMinute) { kontext in
            let z = Zitate.spruch(art: art, am: kontext.date)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: art.symbol)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.symbolWeiss)
                        .frame(width: 28, height: 28)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Palette.altrosa)
                            .environment(\.colorScheme, .light))
                    Text(art.titel).font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(art == .sport ? "„\(z.text)“" : z.text)
                        .font(.body.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    if let von = z.von {
                        Text(von).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .id(z)
                .transition(.opacity)
            }
            .animation(.easeInOut(duration: 0.6), value: z)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    }
}
