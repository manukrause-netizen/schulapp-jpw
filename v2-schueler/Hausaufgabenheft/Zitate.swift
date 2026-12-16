import SwiftUI

/// Sprüche von Sportlerinnen und Sportlern für die Übersicht – motivierend oder lustig, mit Quelle.
/// Nur bekannte, gut belegte Zitate (englische in deutscher Übersetzung). Im Zweifel lieber weglassen.
enum Zitate {
    struct Zitat: Hashable {
        let text: String
        let von: String?
    }

    static let alle: [Zitat] = [
        .init(text: "Ich habe in meiner Karriere mehr als 9000 Würfe verfehlt und fast 300 Spiele verloren. 26-mal sollte ich den entscheidenden Wurf machen – und habe daneben geworfen. Ich bin immer wieder gescheitert. Und genau deshalb habe ich Erfolg.", von: "Michael Jordan, Basketball (Nike-Werbespot, 1997)"),
        .init(text: "Talent gewinnt Spiele, aber Teamwork und Köpfchen gewinnen Meisterschaften.", von: "Michael Jordan, Basketball"),
        .init(text: "Du verfehlst hundert Prozent der Schüsse, die du nicht abgibst.", von: "Wayne Gretzky, Eishockey"),
        .init(text: "Schwebe wie ein Schmetterling, stich wie eine Biene.", von: "Muhammad Ali, Boxen (1964)"),
        .init(text: "Ich habe jede Minute des Trainings gehasst. Aber ich sagte mir: Gib nicht auf. Leide jetzt und lebe den Rest deines Lebens als Champion.", von: "Muhammad Ali, Boxen"),
        .init(text: "Unmöglich ist nur ein großes Wort, mit dem kleine Leute um sich werfen.", von: "Muhammad Ali, Boxen"),
        .init(text: "Erfolg ist kein Zufall. Er ist harte Arbeit, Ausdauer, Lernen und vor allem Liebe zu dem, was du tust.", von: "Pelé, Fußball"),
        .init(text: "Talent ohne harte Arbeit ist nichts.", von: "Cristiano Ronaldo, Fußball"),
        .init(text: "Man muss kämpfen, um seinen Traum zu erreichen. Man muss Opfer bringen und hart arbeiten.", von: "Lionel Messi, Fußball"),
        .init(text: "Lass dich von der Angst, auszuscheiden, nie davon abhalten, mitzuspielen.", von: "Babe Ruth, Baseball"),
        .init(text: "Wir alle haben Träume. Aber damit sie wahr werden, braucht es Entschlossenheit, Selbstdisziplin und Anstrengung.", von: "Jesse Owens, Leichtathletik"),
        .init(text: "Sei Wasser, mein Freund.", von: "Bruce Lee, Kampfkunst (1971)"),
        .init(text: "Stärke kommt nicht vom Gewinnen. Deine Kämpfe machen dich stark.", von: "Arnold Schwarzenegger, Bodybuilding"),
        .init(text: "Weiter, immer weiter!", von: "Oliver Kahn, Fußball"),
        .init(text: "Geht's raus und spielt's Fußball!", von: "Franz Beckenbauer, Fußball (WM 1990)"),
        .init(text: "Schau'n mer mal.", von: "Franz Beckenbauer, Fußball"),
        .init(text: "Der Ball ist rund, und ein Spiel dauert 90 Minuten.", von: "Sepp Herberger, Fußball"),
        .init(text: "Nach dem Spiel ist vor dem Spiel.", von: "Sepp Herberger, Fußball"),
        .init(text: "Fußball ist ein einfaches Spiel: 22 Männer jagen 90 Minuten einem Ball nach, und am Ende gewinnen immer die Deutschen.", von: "Gary Lineker, Fußball (1990)"),
        .init(text: "Fußball ist wie Schach – nur ohne Würfel.", von: "Lukas Podolski, Fußball"),
        .init(text: "Erst hatten wir kein Glück, und dann kam auch noch Pech dazu.", von: "Jürgen Wegmann, Fußball"),
        .init(text: "Mailand oder Madrid – Hauptsache Italien!", von: "Andreas Möller, Fußball"),
        .init(text: "Jede Seite hat zwei Medaillen.", von: "Mario Basler, Fußball"),
        .init(text: "Wir dürfen jetzt nur nicht den Sand in den Kopf stecken.", von: "Lothar Matthäus, Fußball"),
        .init(text: "Manni Bananenflanke, ich Kopf – Tor!", von: "Horst Hrubesch, Fußball"),
        .init(text: "In der Schule gab's für mich Höhen und Tiefen. Die Höhen waren der Fußball.", von: "Thomas Häßler, Fußball"),
        .init(text: "Ich habe fertig!", von: "Giovanni Trapattoni, Fußballtrainer (1998)"),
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
                    Image(systemName: "figure.run")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.symbolWeiss)
                        .frame(width: 28, height: 28)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Palette.altrosa)
                            .environment(\.colorScheme, .light))
                    Text("Sportlerspruch").font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("„\(z.text)“")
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
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture { versatz += 1 }
        .accessibilityHint("Tippen zeigt den nächsten Spruch")
    }
}
