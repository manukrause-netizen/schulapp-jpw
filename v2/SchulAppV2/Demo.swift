#if DEBUG
import Foundation

/// Erfundene Beispieldaten für Screenshots im Simulator (Startargument „-demo YES“).
/// Keine echten Schülerdaten – alle Namen sind ausgedacht.
enum Demo {
    static func dokument() -> SyncDocument {
        var d = SyncDocument()
        let heute = Tag.start(Date())
        let namen: [(String, String)] = [
            ("Lina", "Achterberg"), ("Ben", "Brandl"), ("Mila", "Copic"), ("Jonas", "Dorfner"),
            ("Emma", "Eberlein"), ("Noah", "Fichtl"), ("Sofia", "Gruber"), ("Elias", "Hainz"),
            ("Hannah", "Irlbacher"), ("Luis", "Jäckel"), ("Lea", "Kornprobst"), ("Paul", "Lindner"),
            ("Marie", "Moosbauer"), ("Felix", "Nußbaumer"),
        ]
        var schueler = namen.map { Schueler(vorname: $0.0, nachname: $0.1) }
        schueler[2].teilleistung = .lrs; schueler[2].notenaussetzung = true
        schueler[7].dyskalkulie = true
        schueler[10].medikamente = "Asthmaspray"
        var k7 = Klasse(name: "7a", faecher: ["Deutsch", "Mathematik", "Englisch", "Geschichte/Politik/Geographie"])
        k7.schueler = schueler
        k7.klassenleitung = true
        var k8 = Klasse(name: "8b", faecher: ["Mathematik", "Informatik"])
        k8.schueler = [("Tim", "Obermeier"), ("Anna", "Pfister"), ("Leon", "Quast"), ("Lena", "Reischl"),
                       ("David", "Sailer"), ("Nele", "Thanner")].map { Schueler(vorname: $0.0, nachname: $0.1) }
        var k9 = Klasse(name: "9c", faecher: ["Deutsch", "Wirtschaft und Beruf"])
        k9.schueler = [("Max", "Ulrich"), ("Clara", "Vogl"), ("Finn", "Wimmer"), ("Ida", "Zellner")]
            .map { Schueler(vorname: $0.0, nachname: $0.1) }
        d.klassen = [k7, k8, k9]

        // Stundenplan Mo–Fr
        let plan: [[(Klasse, String)?]] = [
            [(k7, "Deutsch"), (k7, "Deutsch"), (k8, "Mathematik"), (k7, "Mathematik"), nil, (k9, "Wirtschaft und Beruf")],
            [(k7, "Mathematik"), (k9, "Deutsch"), (k9, "Deutsch"), (k7, "Englisch"), (k8, "Informatik"), nil],
            [(k7, "Deutsch"), (k7, "Mathematik"), (k8, "Mathematik"), (k7, "Geschichte/Politik/Geographie"), (k9, "Deutsch"), nil],
            [(k8, "Mathematik"), (k7, "Deutsch"), (k7, "Englisch"), (k9, "Wirtschaft und Beruf"), nil, nil],
            [(k7, "Mathematik"), (k7, "Deutsch"), (k9, "Deutsch"), (k8, "Informatik"), nil, nil],
        ]
        for (tag, stunden) in plan.enumerated() {
            for (i, s) in stunden.enumerated() {
                if let s { d.planStunden.append(PlanStunde(wochentag: tag + 1, stunde: i, klasse: s.0.id, fach: s.1, raum: "R 1.0\(tag + 2)")) }
            }
        }

        // Noten Mathematik und Deutsch 7a
        let themen = [("Mathematik", Note.Art.probe, "Brüche", -60), ("Mathematik", .kurzprobe, "Prozent", -35),
                      ("Mathematik", .probe, "Terme", -10), ("Deutsch", .probe, "Erörterung", -50),
                      ("Deutsch", .kurzprobe, "Rechtschreibung", -20)]
        for (n, t) in themen.enumerated() {
            let nw = Leistungsnachweis(klasse: k7.id, fach: t.0, art: t.1, datum: Tag.plus(heute, t.3), thema: t.2)
            d.nachweise.append(nw)
            for (i, s) in schueler.enumerated() {
                let wert = [2, 3, 1, 4, 2, 3, 5, 2, 3, 4, 1, 3, 2, 4][(i + n * 3) % 14]
                d.noten.append(Note(klasse: k7.id, schueler: s.id, fach: t.0, art: t.1, note: wert, datum: nw.datum, thema: t.2, nachweis: nw.id))
            }
        }
        for (i, s) in schueler.enumerated() where i % 3 == 0 {
            d.noten.append(Note(klasse: k7.id, schueler: s.id, fach: "Mathematik", art: .muendlich, note: 2 + i % 3, datum: Tag.plus(heute, -5 - i), thema: "Abfrage"))
        }

        // Hausaufgaben
        d.hausaufgaben = [
            Hausaufgabe(klasse: k7.id, fach: "Mathematik", text: "Buch S. 84, Nr. 3 a–d", gestellt: Tag.plus(heute, -1), faellig: heute),
            Hausaufgabe(klasse: k7.id, fach: "Deutsch", text: "Gedicht abschreiben und Reimschema markieren", gestellt: Tag.plus(heute, -2), faellig: heute),
            Hausaufgabe(klasse: k7.id, fach: "Englisch", text: "Vocabulary Unit 3 lernen", gestellt: heute, faellig: Tag.plus(heute, 2)),
            Hausaufgabe(klasse: k9.id, fach: "Deutsch", text: "Bewerbungsschreiben überarbeiten", gestellt: Tag.plus(heute, -3), faellig: Tag.plus(heute, 1)),
        ]
        d.hausaufgaben[0].vorgezeigt = Dictionary(uniqueKeysWithValues: schueler.prefix(9).map { ($0.id.uuidString, true) })

        d.proben = [
            Probe(klasse: k7.id, fach: "Englisch", art: .probe, datum: Tag.plus(heute, 6), thema: "Unit 3"),
            Probe(klasse: k8.id, fach: "Mathematik", art: .kurzprobe, datum: Tag.plus(heute, 2), thema: "Lineare Funktionen"),
        ]
        d.aufgaben = [
            Aufgabe(text: "Elternbrief Wintersporttag kopieren", faellig: heute),
            Aufgabe(text: "Bücherliste an Sekretariat", faellig: Tag.plus(heute, 1)),
            Aufgabe(text: "Probe Terme korrigieren"),
        ]
        var liste = Liste(klasse: k7.id, titel: "Geld Wintersporttag")
        liste.haken = Dictionary(uniqueKeysWithValues: schueler.prefix(10).map { ($0.id.uuidString, true) })
        d.listen = [liste, Liste(klasse: k7.id, titel: "Einverständnis Museumsbesuch")]
        d.schuelerEintraege = [
            SchuelerEintrag(klasse: k7.id, schueler: schueler[3].id, art: .hausaufgabe, datum: Tag.plus(heute, -1), fach: "Mathematik"),
            SchuelerEintrag(klasse: k7.id, schueler: schueler[5].id, art: .arbeitsverhalten, datum: Tag.plus(heute, -2), fach: "Deutsch",
                            text: "Arbeitet sehr konzentriert in der Gruppenarbeit."),
        ]
        return d
    }
}
#endif
