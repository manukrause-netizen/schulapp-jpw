import Foundation

/// Eine Unterrichtsstunde an einem bestimmten Tag: aus dem festen Stundenplan (Vorlage)
/// oder, wenn sie nur an diesem Tag abweicht, aus dem Stundeneintrag.
struct Unterricht: Identifiable, Equatable {
    let datum: Date
    let stunde: Int
    let klasse: UUID
    var weitereKlassen: [UUID] = []
    let fach: String
    var weitereFaecher: [String] = []
    let raum: String
    let planung: StundenPlanung?
    let abweichend: Bool
    var id: String { "\(Tag.iso(datum))-\(stunde)" }
    var alleKlassen: [UUID] { [klasse] + weitereKlassen }
    var alleFaecher: [String] { [fach] + weitereFaecher }
    /// „Deutsch“ oder „ES / TE“
    var fachText: String { Faecher.text(alleFaecher) }
    var ausgefallen: Bool { planung?.ausgefallen ?? false }
    var thema: String { planung?.thema ?? "" }
    var inhalt: String { planung?.inhalt ?? "" }
}

extension SyncStore {
    /// „8a + 9a“
    func klassenNamen(_ ids: [UUID]) -> String { ids.map { klassenName($0) }.joined(separator: " + ") }

    /// Stundeneinträge nach Tag (ISO-Datum), damit lange Zeiträume schnell berechnet werden.
    func planungsIndex() -> [String: [StundenPlanung]] {
        Dictionary(grouping: doc.planungen.aktiv) { Tag.iso($0.datum) }
    }

    /// Der Stundeneintrag zu Tag und Stunde (falls es mehrere gibt, der neueste).
    func planung(am tag: Date, stunde: Int, index: [String: [StundenPlanung]]? = nil) -> StundenPlanung? {
        let liste = index?[Tag.iso(tag)] ?? doc.planungen.aktiv.filter { Tag.gleich($0.datum, tag) }
        return liste.filter { $0.stunde == stunde }.max { $0.geaendert < $1.geaendert }
    }

    /// Alle Stunden eines Tages: fester Stundenplan, an diesem Tag geänderte Stunden haben Vorrang.
    /// Leer an Wochenenden und in den Ferien.
    func unterricht(am tag: Date, index: [String: [StundenPlanung]]? = nil) -> [Unterricht] {
        guard Schuljahr.istSchultag(tag) else { return [] }
        let wd = Tag.wochentag(tag)
        let vorlage = doc.planStunden.aktiv.filter { $0.wochentag == wd }
        var out: [Unterricht] = []
        for st in 0..<Schuljahr.stunden.count {
            let v = vorlage.first { $0.stunde == st }
            let p = planung(am: tag, stunde: st, index: index)
            if let p, p.abweichend == true {
                out.append(Unterricht(datum: Tag.start(tag), stunde: st, klasse: p.klasse, weitereKlassen: p.weitereKlassen ?? [],
                                      fach: p.fach, weitereFaecher: p.weitereFaecher ?? [], raum: v?.raum ?? "", planung: p, abweichend: true))
            } else if let v {
                out.append(Unterricht(datum: Tag.start(tag), stunde: st, klasse: v.klasse, weitereKlassen: v.weitereKlassen ?? [],
                                      fach: v.fach, weitereFaecher: v.weitereFaecher ?? [], raum: v.raum, planung: p, abweichend: false))
            }
        }
        return out
    }

    /// Nächster Tag nach `tag`, an dem die Klasse dieses Fach hat (geänderte Stunden berücksichtigt).
    func naechsteStunde(klasse: UUID, fach: String, nach tag: Date) -> Date? {
        guard doc.planStunden.aktiv.contains(where: { $0.alleKlassen.contains(klasse) && $0.alleFaecher.contains(fach) })
                || doc.planungen.aktiv.contains(where: { ($0.klasse == klasse || ($0.weitereKlassen ?? []).contains(klasse))
                    && ($0.fach == fach || ($0.weitereFaecher ?? []).contains(fach)) && $0.abweichend == true })
        else { return nil }
        let idx = planungsIndex()
        var d = Tag.plus(tag, 1)
        for _ in 0..<70 {
            if unterricht(am: d, index: idx).contains(where: { $0.alleKlassen.contains(klasse) && $0.alleFaecher.contains(fach) && !$0.ausgefallen }) { return d }
            d = Tag.plus(d, 1)
        }
        return nil
    }

    /// Speichert Thema/Inhalt (und ggf. Klasse/Fach) einer Stunde. Legt den Eintrag an, wenn es noch keinen gibt.
    func speichere(_ u: Unterricht, _ bearbeiten: (inout StundenPlanung) -> Void) {
        var p = u.planung ?? StundenPlanung(klasse: u.klasse, fach: u.fach, datum: u.datum, stunde: u.stunde)
        if p.abweichend != true { p.klasse = u.klasse; p.fach = u.fach }
        bearbeiten(&p)
        speichere(p, in: \.planungen)
    }

    /// Alle Stunden derselben Klasse im selben Fach ab `u` bis Schuljahresende (ausgefallene übersprungen).
    func folgeStunden(ab u: Unterricht) -> [Unterricht] {
        let idx = planungsIndex()
        var out: [Unterricht] = [u]
        var d = u.datum
        while d < Schuljahr.ende {
            for x in unterricht(am: d, index: idx) where x.klasse == u.klasse && x.fach == u.fach && !x.ausgefallen {
                if Tag.gleich(d, u.datum) && x.stunde <= u.stunde { continue }
                out.append(x)
            }
            d = Tag.plus(d, 1)
        }
        return out
    }

    /// „Auf nächste Stunde übertragen“: Der Inhalt dieser Stunde und aller folgenden geplanten Stunden
    /// im selben Fach der Klasse rutscht eine Stunde nach hinten. Diese Stunde wird leer.
    /// Gibt die Zahl der verschobenen Stunden zurück.
    @discardableResult
    func verschiebeNachHinten(ab u: Unterricht) -> Int {
        let folge = folgeStunden(ab: u)
        let inhalte = folge.map { $0.planung?.inhaltsTeil ?? StundenPlanung.Inhalt() }
        guard let letzte = inhalte.lastIndex(where: { !$0.istLeer }) else { return 0 }
        let jetzt = Date()
        aendern { d in
            for i in stride(from: min(letzte + 1, folge.count - 1), through: 0, by: -1) {
                let neu = i == 0 ? StundenPlanung.Inhalt() : inhalte[i - 1]
                let x = folge[i]
                if let alt = x.planung, let j = d.planungen.firstIndex(where: { $0.id == alt.id }) {
                    d.planungen[j].inhaltsTeil = neu
                    d.planungen[j].geaendert = jetzt
                } else if !neu.istLeer {
                    var p = StundenPlanung(klasse: x.klasse, fach: x.fach, datum: x.datum, stunde: x.stunde)
                    p.inhaltsTeil = neu
                    p.geaendert = jetzt
                    d.planungen.append(p)
                }
            }
        }
        return letzte + 1
    }

    /// Sonstige Tätigkeiten eines Tages.
    func taetigkeiten(am tag: Date) -> [Taetigkeit] {
        doc.taetigkeiten.aktiv.filter { Tag.gleich($0.datum, tag) }
            .sorted { ($0.stunde ?? -1, $0.geaendert) < ($1.stunde ?? -1, $1.geaendert) }
    }
}
