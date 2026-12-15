import SwiftUI

/// Motivierende Sprüche für die Übersicht. Überwiegend eigene Formulierungen,
/// dazu gemeinfreie Klassiker (Autoren lange verstorben).
enum Zitate {
    struct Zitat: Hashable {
        let text: String
        let von: String?
    }

    static let alle: [Zitat] = [
        // Eigene Sprüche
        .init(text: "Jeder Profi hat mal als Anfänger angefangen.", von: nil),
        .init(text: "Fehler sind Beweise dafür, dass du es versuchst.", von: nil),
        .init(text: "Kleine Schritte bringen dich auch ans Ziel.", von: nil),
        .init(text: "Du musst nicht perfekt sein. Du musst nur anfangen.", von: nil),
        .init(text: "Heute ein bisschen besser als gestern – das reicht.", von: nil),
        .init(text: "Wer fragt, lernt mehr als der, der schweigt.", von: nil),
        .init(text: "Üben macht nicht perfekt, aber jeden Tag besser.", von: nil),
        .init(text: "Dein Kopf ist ein Muskel. Jede Aufgabe trainiert ihn.", von: nil),
        .init(text: "Erst die Hausaufgabe, dann die Freizeit – dann genießt du sie doppelt.", von: nil),
        .init(text: "Aufgeben ist leicht. Dranbleiben macht dich stark.", von: nil),
        .init(text: "Was du heute lernst, kann dir keiner mehr nehmen.", von: nil),
        .init(text: "Schwierig heißt nicht unmöglich.", von: nil),
        .init(text: "Du schaffst mehr, als du denkst.", von: nil),
        .init(text: "Mut ist, es trotzdem zu probieren.", von: nil),
        .init(text: "Ein Plan macht aus einem Berg viele kleine Hügel.", von: nil),
        .init(text: "Konzentration ist eine Superkraft. Handy weg, los geht's!", von: nil),
        .init(text: "Nicht vergleichen – nur mit dir selbst von gestern.", von: nil),
        .init(text: "Jede Note ist nur ein Zwischenstand.", von: nil),
        .init(text: "Gute Ideen kommen beim Tun, nicht beim Warten.", von: nil),
        .init(text: "Ein „Noch nicht“ ist kein „Nie“.", von: nil),
        .init(text: "Zusammen lernt es sich leichter. Frag deine Klasse!", von: nil),
        .init(text: "Pausen gehören zum Lernen dazu.", von: nil),
        .init(text: "Wer früh anfängt, hat am Ende mehr Zeit.", von: nil),
        .init(text: "Stolpern ist erlaubt. Liegenbleiben nicht.", von: nil),
        .init(text: "Du bist mehr als deine schlechteste Note.", von: nil),
        .init(text: "Jede erledigte Aufgabe ist ein kleiner Sieg.", von: nil),
        .init(text: "Ordnung im Heft ist Ordnung im Kopf.", von: nil),
        .init(text: "Lieber eine Frage zu viel als eine zu wenig.", von: nil),
        .init(text: "Talent hilft. Fleiß gewinnt.", von: nil),
        .init(text: "Probier es aus – du kannst nur dazulernen.", von: nil),
        .init(text: "Heute ist ein guter Tag, um etwas Neues zu lernen.", von: nil),
        .init(text: "Wer liest, reist in andere Welten.", von: nil),
        .init(text: "Deine Zukunft beginnt mit dem, was du heute tust.", von: nil),
        .init(text: "Sei freundlich – zu anderen und zu dir selbst.", von: nil),
        .init(text: "Vokabeln sind wie Bausteine: Jeden Tag ein paar, und bald steht ein Haus.", von: nil),
        .init(text: "Lernen heißt, Neugier zu füttern.", von: nil),
        .init(text: "Wenn es schwer wird, bist du kurz davor, etwas zu lernen.", von: nil),
        .init(text: "Du musst den ganzen Weg nicht sehen. Nur den nächsten Schritt.", von: nil),
        .init(text: "Ein Lächeln am Morgen macht den Schultag leichter.", von: nil),
        .init(text: "Hilf anderen – dabei lernst du selbst am meisten.", von: nil),
        .init(text: "Ziele aufschreiben macht sie greifbar.", von: nil),
        .init(text: "Wiederholen ist das Geheimnis guter Noten.", von: nil),
        .init(text: "Nicht schneller lernen, sondern regelmäßiger.", von: nil),
        .init(text: "Deine Ideen sind wichtig. Trau dich, sie zu sagen.", von: nil),
        .init(text: "Ausreden bringen dich nicht weiter. Anfangen schon.", von: nil),
        .init(text: "Jeder Tag hat eine neue Chance.", von: nil),
        .init(text: "Wer übt, wird sicher. Wer sicher ist, hat weniger Angst.", von: nil),
        .init(text: "Ein voller Kopf braucht frische Luft. Geh mal raus!", von: nil),
        .init(text: "Kein Meister ist vom Himmel gefallen.", von: "Sprichwort"),
        .init(text: "Übung macht den Meister.", von: "Sprichwort"),
        .init(text: "Steter Tropfen höhlt den Stein.", von: "Sprichwort"),
        .init(text: "Aller Anfang ist schwer.", von: "Sprichwort"),
        .init(text: "Was Hänschen nicht lernt, lernt Hans nimmermehr – aber Hans kann es trotzdem versuchen.", von: nil),
        .init(text: "Morgenstund hat Gold im Mund.", von: "Sprichwort"),
        .init(text: "Gemeinsam sind wir stark.", von: "Sprichwort"),
        .init(text: "Wo ein Wille ist, ist auch ein Weg.", von: "Sprichwort"),
        .init(text: "Rom wurde auch nicht an einem Tag erbaut.", von: "Sprichwort"),
        .init(text: "Ohne Fleiß kein Preis.", von: "Sprichwort"),
        .init(text: "Durch Fragen wird man klug.", von: "Sprichwort"),
        .init(text: "Wer rastet, der rostet.", von: "Sprichwort"),
        .init(text: "Schritt für Schritt kommt man auch ans Ziel.", von: "Sprichwort"),
        .init(text: "Die Übung ist der beste Lehrmeister.", von: "Sprichwort"),
        .init(text: "Hinfallen ist keine Schande. Liegenbleiben schon.", von: "Sprichwort"),
        .init(text: "Ein jeder Weg beginnt mit dem ersten Schritt.", von: "Sprichwort"),
        .init(text: "Geduld bringt Rosen.", von: "Sprichwort"),
        .init(text: "Es ist noch kein Gelehrter vom Himmel gefallen.", von: "Sprichwort"),
        .init(text: "Wer A sagt, kann auch B lernen.", von: nil),
        .init(text: "Lesen ist Kino im Kopf.", von: nil),
        .init(text: "Mathe ist wie ein Rätsel. Jede Lösung macht Spaß.", von: nil),
        .init(text: "Englisch öffnet Türen in die ganze Welt.", von: nil),
        .init(text: "Neugier ist der Anfang von allem Wissen.", von: nil),
        .init(text: "Gib nicht auf, bevor du es dreimal probiert hast.", von: nil),
        .init(text: "Gut geschlafen ist halb gelernt.", von: nil),
        .init(text: "Ein Ziel ohne Plan ist nur ein Wunsch.", von: nil),
        .init(text: "Sei stolz auf das, was du schon kannst.", von: nil),
        .init(text: "Hausaufgaben von heute sind die Sicherheit für die Probe von morgen.", von: nil),
        .init(text: "Lernen geht leichter, wenn man weiß, wofür.", von: nil),
        .init(text: "Lass dich nicht entmutigen. Jeder lernt in seinem Tempo.", von: nil),
        .init(text: "Bleib neugierig!", von: nil),
        .init(text: "Ein guter Tag beginnt mit einem gepackten Schulranzen.", von: nil),
        .init(text: "Wer zuhört, versteht mehr.", von: nil),
        .init(text: "Zehn Minuten üben jeden Tag sind besser als zwei Stunden am Sonntag.", von: nil),
        .init(text: "Sei die Person, die anderen Mut macht.", von: nil),
        .init(text: "Auch Superhelden mussten erst trainieren.", von: nil),
        .init(text: "Du kannst nicht alles auf einmal. Aber du kannst jetzt etwas.", von: nil),
        .init(text: "Die beste Zeit zu lernen ist jetzt.", von: nil),

        // Gemeinfreie Klassiker
        .init(text: "Es ist nicht genug zu wissen, man muss auch anwenden; es ist nicht genug zu wollen, man muss auch tun.", von: "Johann Wolfgang von Goethe"),
        .init(text: "Auch aus Steinen, die einem in den Weg gelegt werden, kann man Schönes bauen.", von: "Johann Wolfgang von Goethe"),
        .init(text: "Man sieht nur, was man weiß.", von: "Johann Wolfgang von Goethe"),
        .init(text: "Eine Reise von tausend Meilen beginnt mit dem ersten Schritt.", von: "Laotse"),
        .init(text: "Lernen ist wie Rudern gegen den Strom. Hört man damit auf, treibt man zurück.", von: "Laozi zugeschrieben"),
        .init(text: "Es ist egal, wie langsam du gehst, solange du nicht stehen bleibst.", von: "Konfuzius"),
        .init(text: "Lernen, ohne zu denken, ist eitel; denken, ohne zu lernen, ist gefährlich.", von: "Konfuzius"),
        .init(text: "Sage es mir, und ich vergesse es; zeige es mir, und ich erinnere mich; lass es mich tun, und ich behalte es.", von: "Konfuzius zugeschrieben"),
        .init(text: "Nicht weil es schwer ist, wagen wir es nicht, sondern weil wir es nicht wagen, ist es schwer.", von: "Seneca"),
        .init(text: "Nicht für die Schule, sondern für das Leben lernen wir.", von: "nach Seneca"),
        .init(text: "Solange du lebst, lerne, wie man lebt.", von: "Seneca"),
        .init(text: "Wir sind, was wir wiederholt tun.", von: "nach Aristoteles"),
        .init(text: "Der Anfang ist die Hälfte des Ganzen.", von: "Aristoteles"),
        .init(text: "Ich weiß, dass ich nichts weiß.", von: "Sokrates"),
        .init(text: "Wer nichts weiß, muss alles glauben.", von: "Marie von Ebner-Eschenbach"),
        .init(text: "Wer immer tut, was er schon kann, bleibt immer das, was er schon ist.", von: "Henry Ford zugeschrieben"),
        .init(text: "Phantasie ist wichtiger als Wissen, denn Wissen ist begrenzt.", von: "Albert Einstein"),
        .init(text: "Ich habe keine besondere Begabung, sondern bin nur leidenschaftlich neugierig.", von: "Albert Einstein"),
        .init(text: "Das Leben ist wie Fahrradfahren. Um die Balance zu halten, musst du in Bewegung bleiben.", von: "Albert Einstein"),
        .init(text: "Genie ist ein Prozent Inspiration und neunundneunzig Prozent Transpiration.", von: "Thomas Edison"),
        .init(text: "Ich bin nicht gescheitert. Ich habe nur 10.000 Wege gefunden, die nicht funktionieren.", von: "Thomas Edison zugeschrieben"),
        .init(text: "Was wir wissen, ist ein Tropfen; was wir nicht wissen, ein Ozean.", von: "Isaac Newton"),
        .init(text: "Ernst ist das Leben, heiter ist die Kunst.", von: "Friedrich Schiller"),
        .init(text: "Wer gar zu viel bedenkt, wird wenig leisten.", von: "Friedrich Schiller"),
        .init(text: "Der Weg ist das Ziel.", von: "nach Konfuzius"),
        .init(text: "Wissen ist Macht.", von: "Francis Bacon"),
    ]

    /// Zitat für einen Zeitpunkt: wechselt alle `sekunden`, in fester, gemischter Reihenfolge.
    static func zitat(fuer zeit: Date, alle sekunden: TimeInterval = 20) -> Zitat {
        let schritt = Int(zeit.timeIntervalSince1970 / sekunden)
        // Fester „Mischfaktor“ (teilerfremd zur Anzahl), damit aufeinanderfolgende Sprüche nicht nebeneinander stehen.
        let n = alle.count
        var faktor = 37
        while gcd(faktor, n) != 1 { faktor += 1 }
        return alle[(schritt * faktor) % n]
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
}

/// Kachel mit wechselndem Spruch. Wechselt automatisch, ein Tipp zeigt sofort den nächsten.
struct ZitatKachel: View {
    @State private var versatz = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 20)) { kontext in
            let basis = Zitate.zitat(fuer: kontext.date)
            let i = (Zitate.alle.firstIndex(of: basis) ?? 0) + versatz
            let z = Zitate.alle[((i % Zitate.alle.count) + Zitate.alle.count) % Zitate.alle.count]
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "quote.opening")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.symbolWeiss)
                        .frame(width: 34, height: 34)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Palette.altrosa)
                            .environment(\.colorScheme, .light))
                    Text("Spruch des Moments").font(.title3.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("„\(z.text)“")
                        .font(.title3.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    if let von = z.von {
                        Text("– \(von)").font(.callout).foregroundStyle(.secondary)
                    }
                }
                .id(z)
                .transition(.opacity)
            }
            .animation(.easeInOut(duration: 0.6), value: z)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture { versatz += 1 }
        .accessibilityHint("Tippen zeigt den nächsten Spruch")
    }
}
