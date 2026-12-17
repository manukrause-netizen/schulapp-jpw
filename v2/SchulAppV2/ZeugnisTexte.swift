import Foundation

/// Schuleigene Zeugniskommentare der JPW (selbst formuliert nach Stufenmodell und LehrplanPLUS Mittelschule).
/// Ergänzen die Bausteine in `Bausteine.sozial`, `Bausteine.lernArbeit`, `zusatz`, `kompetenzSatz` und `fachSatz`,
/// damit je Teilbereich und Stufe mindestens drei Kommentare zur Auswahl stehen.
/// Je Eintrag: (Präsens für Zwischenzeugnis/LEG, Präteritum für Jahres- und Abschlusszeugnis).
extension Bausteine {
    typealias Paar = (String, String)

    /// Weitere Kommentare je Teilbereich (Sozial-, Lern- und Arbeitsverhalten) und Stufe.
    static let weitere: [String: [String: [Paar]]] = [
        "sv.verantwortung": [
            "1": [("[N] geht mit Eigentum der Schule und anderer stets sorgsam um und achtet von sich aus auf ein gutes Miteinander.",
                   "[N] ging mit Eigentum der Schule und anderer stets sorgsam um und achtete von sich aus auf ein gutes Miteinander.")],
            "2": [("[N] verhält sich rücksichtsvoll und trägt zu einer angenehmen Atmosphäre in der Klasse bei.",
                   "[N] verhielt sich rücksichtsvoll und trug zu einer angenehmen Atmosphäre in der Klasse bei.")],
            "3": [("[N] verhält sich im Schulalltag überwiegend rücksichtsvoll.",
                   "[N] verhielt sich im Schulalltag überwiegend rücksichtsvoll.")],
            "4": [("[N] braucht gelegentlich Hinweise, um rücksichtsvoll mit anderen und mit Material umzugehen.",
                   "[N] brauchte gelegentlich Hinweise, um rücksichtsvoll mit anderen und mit Material umzugehen.")],
            "5a": [("[N] nimmt auf andere noch zu wenig Rücksicht; klare Absprachen zwischen Elternhaus und Schule werden empfohlen.",
                    "[N] nahm auf andere noch zu wenig Rücksicht; klare Absprachen zwischen Elternhaus und Schule wurden empfohlen.")],
            "5b": [("[N] stört das Miteinander in der Klasse bisher häufig. Eine enge Zusammenarbeit von Elternhaus und Schule ist notwendig.",
                    "[N] störte das Miteinander in der Klasse bisher häufig. Eine enge Zusammenarbeit von Elternhaus und Schule war notwendig.")]
        ],
        "sv.kooperation": [
            "1": [("[N] unterstützt Mitschülerinnen und Mitschüler von sich aus und erklärt Inhalte geduldig.",
                   "[N] unterstützte Mitschülerinnen und Mitschüler von sich aus und erklärte Inhalte geduldig.")],
            "2": [("[N] geht auf die Ideen anderer ein und hilft bereitwillig, wenn jemand Unterstützung braucht.",
                   "[N] ging auf die Ideen anderer ein und half bereitwillig, wenn jemand Unterstützung brauchte.")],
            "3": [("[N] arbeitet mit vertrauten Partnerinnen und Partnern gut zusammen.",
                   "[N] arbeitete mit vertrauten Partnerinnen und Partnern gut zusammen.")],
            "4": [("[N] überlässt in der Gruppe die Arbeit häufig anderen.",
                   "[N] überließ in der Gruppe die Arbeit häufig anderen.")],
            "5a": [("[N] hält sich in Gruppenarbeiten noch selten an gemeinsame Absprachen; ein fester Arbeitsauftrag hilft [ihm].",
                    "[N] hielt sich in Gruppenarbeiten noch selten an gemeinsame Absprachen; ein fester Arbeitsauftrag half [ihm].")],
            "5b": [("[N] lehnt die Zusammenarbeit mit anderen bisher meist ab. Es wird empfohlen, zunächst in kleinen Schritten mit einem festen Partner zu arbeiten.",
                    "[N] lehnte die Zusammenarbeit mit anderen bisher meist ab. Es wurde empfohlen, zunächst in kleinen Schritten mit einem festen Partner zu arbeiten.")]
        ],
        "sv.kommunikation": [
            "1": [("[N] drückt sich gegenüber Lehrkräften und Mitschülern stets höflich und treffend aus und geht auf Gesprächsbeiträge anderer ein.",
                   "[N] drückte sich gegenüber Lehrkräften und Mitschülern stets höflich und treffend aus und ging auf Gesprächsbeiträge anderer ein.")],
            "2": [("[N] begegnet Lehrkräften und Mitschülern freundlich und respektvoll.",
                   "[N] begegnete Lehrkräften und Mitschülern freundlich und respektvoll.")],
            "3": [("[N] verhält sich im Umgangston meist angemessen.",
                   "[N] verhielt sich im Umgangston meist angemessen.")],
            "4": [("[N] findet nicht immer den passenden Ton; Hinweise darauf nimmt [er] meist an.",
                   "[N] fand nicht immer den passenden Ton; Hinweise darauf nahm [er] meist an.")],
            "5a": [("[N] wählt im Umgang mit anderen häufig einen unangemessenen Ton. Ein höflicher Umgangston sollte gezielt geübt werden.",
                    "[N] wählte im Umgang mit anderen häufig einen unangemessenen Ton. Ein höflicher Umgangston sollte gezielt geübt werden.")],
            "5b": [("[N] verletzt im Gespräch bisher oft die Regeln eines respektvollen Umgangs. Regelmäßige Rückmeldegespräche werden empfohlen.",
                    "[N] verletzte im Gespräch bisher oft die Regeln eines respektvollen Umgangs. Regelmäßige Rückmeldegespräche wurden empfohlen.")]
        ],
        "sv.konflikt": [
            "1": [("[N] nimmt Kritik offen an, gesteht eigene Fehler ein und geht auf andere zu.",
                   "[N] nahm Kritik offen an, gestand eigene Fehler ein und ging auf andere zu.")],
            "2": [("[N] bleibt auch in Streitsituationen ruhig und kann Kritik annehmen.",
                   "[N] blieb auch in Streitsituationen ruhig und konnte Kritik annehmen.")],
            "3": [("[N] kann Kritik meist annehmen und regt sich nach einem Streit schnell wieder ab.",
                   "[N] konnte Kritik meist annehmen und regte sich nach einem Streit schnell wieder ab.")],
            "4": [("[N] reagiert in Konflikten manchmal unbeherrscht, ist aber zu einem klärenden Gespräch bereit.",
                   "[N] reagierte in Konflikten manchmal unbeherrscht, war aber zu einem klärenden Gespräch bereit.")],
            "5a": [("[N] gerät häufig in Streit und sieht eigene Anteile daran noch kaum. Ein gemeinsames Gespräch mit den Erziehungsberechtigten wird empfohlen.",
                    "[N] geriet häufig in Streit und sah eigene Anteile daran noch kaum. Ein gemeinsames Gespräch mit den Erziehungsberechtigten wurde empfohlen.")],
            "5b": [("[N] trägt Konflikte bisher oft mit Worten oder körperlich aus. Unterstützung durch Jugendsozialarbeit oder Schulpsychologie wird empfohlen.",
                    "[N] trug Konflikte bisher oft mit Worten oder körperlich aus. Unterstützung durch Jugendsozialarbeit oder Schulpsychologie wurde empfohlen.")]
        ],
        "lav.interesse": [
            "1": [("[N] beschäftigt sich auch über den Unterricht hinaus mit den Themen und bereichert den Unterricht mit [sein]em Wissen.",
                   "[N] beschäftigte sich auch über den Unterricht hinaus mit den Themen und bereicherte den Unterricht mit [sein]em Wissen.")],
            "2": [("[N] bringt sich regelmäßig mit überlegten Beiträgen in den Unterricht ein.",
                   "[N] brachte sich regelmäßig mit überlegten Beiträgen in den Unterricht ein.")],
            "3": [("[N] meldet sich vor allem dann, wenn [er] sich [sein]er Antwort sicher ist.",
                   "[N] meldete sich vor allem dann, wenn [er] sich [sein]er Antwort sicher war.")],
            "4": [("[N] arbeitet im Unterricht eher zurückhaltend mit und muss häufig zur Mitarbeit aufgefordert werden.",
                   "[N] arbeitete im Unterricht eher zurückhaltend mit und musste häufig zur Mitarbeit aufgefordert werden.")],
            "5a": [("[N] zeigt am Unterricht kaum Interesse und beteiligt sich nur nach Aufforderung.",
                    "[N] zeigte am Unterricht kaum Interesse und beteiligte sich nur nach Aufforderung.")],
            "5b": [("[N] verweigert die Mitarbeit bisher häufig. Gemeinsam vereinbarte Ziele mit Elternhaus und Schule werden empfohlen.",
                    "[N] verweigerte die Mitarbeit bisher häufig. Gemeinsam vereinbarte Ziele mit Elternhaus und Schule wurden empfohlen.")]
        ],
        "lav.konzentration": [
            "1": [("[N] arbeitet zügig, genau und lässt sich auch von Unruhe nicht ablenken.",
                   "[N] arbeitete zügig, genau und ließ sich auch von Unruhe nicht ablenken.")],
            "2": [("[N] bearbeitet Aufgaben in angemessenem Tempo und mit Ausdauer.",
                   "[N] bearbeitete Aufgaben in angemessenem Tempo und mit Ausdauer.")],
            "3": [("[N] arbeitet in kurzen Phasen konzentriert; bei Schwierigkeiten gibt [er] gelegentlich zu schnell auf.",
                   "[N] arbeitete in kurzen Phasen konzentriert; bei Schwierigkeiten gab [er] gelegentlich zu schnell auf.")],
            "4": [("[N] arbeitet oft flüchtig und beendet Aufgaben nicht immer.",
                   "[N] arbeitete oft flüchtig und beendete Aufgaben nicht immer.")],
            "5a": [("[N] bricht Aufgaben häufig vorzeitig ab; kleine Arbeitsschritte mit Kontrolle werden empfohlen.",
                    "[N] brach Aufgaben häufig vorzeitig ab; kleine Arbeitsschritte mit Kontrolle wurden empfohlen.")],
            "5b": [("[N] kann sich bisher kaum auf den Unterricht einlassen und lenkt sich und andere häufig ab. Eine enge Begleitung im Unterricht wird empfohlen.",
                    "[N] konnte sich bisher kaum auf den Unterricht einlassen und lenkte sich und andere häufig ab. Eine enge Begleitung im Unterricht wurde empfohlen.")]
        ],
        "lav.organisation": [
            "1": [("[N] arbeitet in offenen Lernphasen äußerst selbstständig und nutzt [sein]e Zeit sinnvoll.",
                   "[N] arbeitete in offenen Lernphasen äußerst selbstständig und nutzte [sein]e Zeit sinnvoll.")],
            "2": [("[N] arbeitet selbstständig und teilt sich [sein]e Zeit gut ein.",
                   "[N] arbeitete selbstständig und teilte sich [sein]e Zeit gut ein.")],
            "3": [("[N] arbeitet nach klaren Vorgaben selbstständig; Hefte führt [er] meist ordentlich.",
                   "[N] arbeitete nach klaren Vorgaben selbstständig; Hefte führte [er] meist ordentlich.")],
            "4": [("[N] vergisst Hausaufgaben und Arbeitsmaterial gelegentlich; [sein]e Hefte sind lückenhaft.",
                   "[N] vergaß Hausaufgaben und Arbeitsmaterial gelegentlich; [sein]e Hefte waren lückenhaft.")],
            "5a": [("[N] benötigt bei der Planung der Arbeit noch viel Hilfe; Hefte und Mappen sind häufig unvollständig.",
                    "[N] benötigte bei der Planung der Arbeit noch viel Hilfe; Hefte und Mappen waren häufig unvollständig.")],
            "5b": [("[N] bringt bisher kaum Material mit und erledigt Hausaufgaben nur selten. Ein fester Lernplatz und Lernzeiten zu Hause werden empfohlen.",
                    "[N] brachte bisher kaum Material mit und erledigte Hausaufgaben nur selten. Ein fester Lernplatz und Lernzeiten zu Hause wurden empfohlen.")]
        ],
        "lav.reflexion": [
            "1": [("[N] nutzt Rückmeldungen gezielt, um [sein]e Arbeit zu verbessern.",
                   "[N] nutzte Rückmeldungen gezielt, um [sein]e Arbeit zu verbessern.")],
            "2": [("[N] nimmt Hinweise zu [sein]er Arbeit an und setzt sie meist um.",
                   "[N] nahm Hinweise zu [sein]er Arbeit an und setzte sie meist um.")],
            "3": [("[N] erkennt Fehler bei der Kontrolle meist selbst.",
                   "[N] erkannte Fehler bei der Kontrolle meist selbst.")],
            "4": [("[N] überprüft [sein]e Ergebnisse nur nach Aufforderung.",
                   "[N] überprüfte [sein]e Ergebnisse nur nach Aufforderung.")],
            "5a": [("[N] überschätzt [sein]e Leistungen häufig; regelmäßige Selbstkontrolle wird empfohlen.",
                    "[N] überschätzte [sein]e Leistungen häufig; regelmäßige Selbstkontrolle wurde empfohlen.")],
            "5b": [("[N] nimmt Rückmeldungen zu [sein]er Arbeit bisher kaum an. Regelmäßige Lerngespräche werden empfohlen.",
                    "[N] nahm Rückmeldungen zu [sein]er Arbeit bisher kaum an. Regelmäßige Lerngespräche wurden empfohlen.")]
        ],

        // MARK: Deutsch (auch Deutsch als Zweitsprache)
        "k.Deutsch.0": [
            "1": [("[N] spricht frei, sachlich und gut verständlich und geht in Gesprächen gezielt auf andere ein.",
                   "[N] sprach frei, sachlich und gut verständlich und ging in Gesprächen gezielt auf andere ein.")],
            "2": [("[N] trägt Inhalte verständlich vor und beteiligt sich angemessen an Gesprächen.",
                   "[N] trug Inhalte verständlich vor und beteiligte sich angemessen an Gesprächen.")],
            "3": [("[N] äußert sich in Gesprächen meist verständlich; bei Vorträgen braucht [er] noch Stichpunkte als Stütze.",
                   "[N] äußerte sich in Gesprächen meist verständlich; bei Vorträgen brauchte [er] noch Stichpunkte als Stütze.")],
            "4": [("[N] beteiligt sich wenig an Gesprächen; [sein]e Beiträge sind teilweise ungenau.",
                   "[N] beteiligte sich wenig an Gesprächen; [sein]e Beiträge waren teilweise ungenau.")],
            "5a": [("[D] fällt es schwer, zusammenhängend zu sprechen und anderen aufmerksam zuzuhören.",
                    "[D] fiel es schwer, zusammenhängend zu sprechen und anderen aufmerksam zuzuhören.")],
            "5b": [("[N] kann Gesprächsinhalte bisher kaum wiedergeben. Häufiges Erzählen und Nacherzählen wird empfohlen.",
                    "[N] konnte Gesprächsinhalte bisher kaum wiedergeben. Häufiges Erzählen und Nacherzählen wurde empfohlen.")]
        ],
        "k.Deutsch.1": [
            "1": [("[N] liest flüssig und betont, erschließt auch anspruchsvolle Texte selbstständig und nutzt Medien kritisch.",
                   "[N] las flüssig und betont, erschloss auch anspruchsvolle Texte selbstständig und nutzte Medien kritisch.")],
            "2": [("[N] liest sicher und entnimmt Texten gezielt Informationen.",
                   "[N] las sicher und entnahm Texten gezielt Informationen.")],
            "3": [("[N] versteht die wesentlichen Aussagen altersgemäßer Texte und setzt Lesetechniken meist passend ein.",
                   "[N] verstand die wesentlichen Aussagen altersgemäßer Texte und setzte Lesetechniken meist passend ein.")],
            "4": [("[N] liest noch stockend und erfasst Texte teilweise nur oberflächlich.",
                   "[N] las noch stockend und erfasste Texte teilweise nur oberflächlich.")],
            "5a": [("[D] gelingt es selten, Texten wichtige Informationen zu entnehmen; tägliches Lesen wird empfohlen.",
                    "[D] gelang es selten, Texten wichtige Informationen zu entnehmen; tägliches Lesen wurde empfohlen.")],
            "5b": [("[N] kann einfache Texte bisher nicht sinnentnehmend lesen. Tägliches lautes Lesen mit Unterstützung wird empfohlen.",
                    "[N] konnte einfache Texte bisher nicht sinnentnehmend lesen. Tägliches lautes Lesen mit Unterstützung wurde empfohlen.")]
        ],
        "k.Deutsch.2": [
            "1": [("[N] verfasst Texte sprachlich gewandt, gut gegliedert und passend zur Schreibaufgabe.",
                   "[N] verfasste Texte sprachlich gewandt, gut gegliedert und passend zur Schreibaufgabe.")],
            "2": [("[N] schreibt verständliche und überwiegend fehlerarme Texte zu verschiedenen Schreibanlässen.",
                   "[N] schrieb verständliche und überwiegend fehlerarme Texte zu verschiedenen Schreibanlässen.")],
            "3": [("[N] schreibt Texte mit erkennbarem Aufbau; Ausdruck und Rechtschreibung sind noch ausbaufähig.",
                   "[N] schrieb Texte mit erkennbarem Aufbau; Ausdruck und Rechtschreibung waren noch ausbaufähig.")],
            "4": [("[N] schreibt kurze Texte; Aufbau und Rechtschreibung weisen noch Mängel auf.",
                   "[N] schrieb kurze Texte; Aufbau und Rechtschreibung wiesen noch Mängel auf.")],
            "5a": [("[N] schreibt Texte mit vielen Fehlern und ohne klaren Aufbau; Schreibpläne können [ihm] helfen.",
                    "[N] schrieb Texte mit vielen Fehlern und ohne klaren Aufbau; Schreibpläne konnten [ihm] helfen.")],
            "5b": [("[N] kann bisher keine zusammenhängenden Texte verfassen. Regelmäßiges Abschreiben und Üben von Grundwortschatz wird empfohlen.",
                    "[N] konnte bisher keine zusammenhängenden Texte verfassen. Regelmäßiges Abschreiben und Üben von Grundwortschatz wurde empfohlen.")]
        ],
        "k.Deutsch.3": [
            "1": [("[N] beherrscht die behandelten grammatischen Regeln sicher und nutzt sie gezielt beim Schreiben.",
                   "[N] beherrschte die behandelten grammatischen Regeln sicher und nutzte sie gezielt beim Schreiben.")],
            "2": [("[N] wendet die behandelten Regeln zu Wortarten und Satzbau sicher an.",
                   "[N] wandte die behandelten Regeln zu Wortarten und Satzbau sicher an.")],
            "3": [("[N] bestimmt Wortarten und Satzglieder meist richtig.",
                   "[N] bestimmte Wortarten und Satzglieder meist richtig.")],
            "4": [("[N] wendet grammatische Regeln mit Hilfen teilweise richtig an.",
                   "[N] wandte grammatische Regeln mit Hilfen teilweise richtig an.")],
            "5a": [("[N] hat bei Wortarten und Satzbau noch große Unsicherheiten; Übungen mit Lösungskontrolle werden empfohlen.",
                    "[N] hatte bei Wortarten und Satzbau noch große Unsicherheiten; Übungen mit Lösungskontrolle wurden empfohlen.")],
            "5b": [("[N] kann grundlegende Regeln der Sprache bisher nicht anwenden. Kleinschrittiges Üben mit Unterstützung wird empfohlen.",
                    "[N] konnte grundlegende Regeln der Sprache bisher nicht anwenden. Kleinschrittiges Üben mit Unterstützung wurde empfohlen.")]
        ],

        // MARK: Mathematik
        "k.Mathematik.0": [
            "1": [("[N] rechnet sicher und gewandt, auch im Kopf, und wählt geschickte Rechenwege.",
                   "[N] rechnete sicher und gewandt, auch im Kopf, und wählte geschickte Rechenwege.")],
            "2": [("[N] beherrscht die Grundrechenarten im behandelten Zahlenraum sicher.",
                   "[N] beherrschte die Grundrechenarten im behandelten Zahlenraum sicher.")],
            "3": [("[N] löst Rechenaufgaben meist richtig; beim Kopfrechnen ist [er] noch unsicher.",
                   "[N] löste Rechenaufgaben meist richtig; beim Kopfrechnen war [er] noch unsicher.")],
            "4": [("[N] wendet die erlernten Rechenverfahren nur bei einfachen Aufgaben sicher an.",
                   "[N] wandte die erlernten Rechenverfahren nur bei einfachen Aufgaben sicher an.")],
            "5a": [("[N] macht beim Rechnen noch viele Fehler; tägliches Üben der Grundrechenarten wird empfohlen.",
                    "[N] machte beim Rechnen noch viele Fehler; tägliches Üben der Grundrechenarten wurde empfohlen.")],
            "5b": [("[N] beherrscht grundlegende Rechenverfahren bisher nicht. Üben mit Anschauungsmaterial wird empfohlen.",
                    "[N] beherrschte grundlegende Rechenverfahren bisher nicht. Üben mit Anschauungsmaterial wurde empfohlen.")]
        ],
        "k.Mathematik.1": [
            "1": [("[N] löst auch komplexe Sachaufgaben selbstständig, plant Lösungswege und überprüft Ergebnisse auf Sinn.",
                   "[N] löste auch komplexe Sachaufgaben selbstständig, plante Lösungswege und überprüfte Ergebnisse auf Sinn.")],
            "2": [("[N] entnimmt Sachaufgaben die wichtigen Angaben und löst sie meist sicher.",
                   "[N] entnahm Sachaufgaben die wichtigen Angaben und löste sie meist sicher.")],
            "3": [("[N] löst einfache Sachaufgaben; bei mehrschrittigen Aufgaben braucht [er] Hilfen.",
                   "[N] löste einfache Sachaufgaben; bei mehrschrittigen Aufgaben brauchte [er] Hilfen.")],
            "4": [("[N] findet bei Sachaufgaben nur mit Unterstützung einen Lösungsweg.",
                   "[N] fand bei Sachaufgaben nur mit Unterstützung einen Lösungsweg.")],
            "5a": [("[D] gelingt es selten, Sachaufgaben zu verstehen und zu lösen; genaues Lesen und Markieren wird empfohlen.",
                    "[D] gelang es selten, Sachaufgaben zu verstehen und zu lösen; genaues Lesen und Markieren wurde empfohlen.")],
            "5b": [("[N] kann Sachaufgaben bisher nicht selbstständig lösen. Üben an einfachen Alltagsbeispielen wird empfohlen.",
                    "[N] konnte Sachaufgaben bisher nicht selbstständig lösen. Üben an einfachen Alltagsbeispielen wurde empfohlen.")]
        ],
        "k.Mathematik.2": [
            "1": [("[N] rechnet Größen sicher um und schätzt Längen, Gewichte und Zeiten treffend ein.",
                   "[N] rechnete Größen sicher um und schätzte Längen, Gewichte und Zeiten treffend ein.")],
            "2": [("[N] rechnet mit Größen und Einheiten sicher.",
                   "[N] rechnete mit Größen und Einheiten sicher.")],
            "3": [("[N] wandelt Einheiten meist richtig um.",
                   "[N] wandelte Einheiten meist richtig um.")],
            "4": [("[N] ist beim Umrechnen von Einheiten noch unsicher.",
                   "[N] war beim Umrechnen von Einheiten noch unsicher.")],
            "5a": [("[N] verwechselt Einheiten noch häufig; Üben mit Umrechnungstabellen wird empfohlen.",
                    "[N] verwechselte Einheiten noch häufig; Üben mit Umrechnungstabellen wurde empfohlen.")],
            "5b": [("[N] kann Größen bisher nicht sicher messen und umrechnen. Messen im Alltag wird empfohlen.",
                    "[N] konnte Größen bisher nicht sicher messen und umrechnen. Messen im Alltag wurde empfohlen.")]
        ],
        "k.Mathematik.3": [
            "1": [("[N] zeichnet und konstruiert sehr genau und berechnet Flächen und Körper sicher.",
                   "[N] zeichnete und konstruierte sehr genau und berechnete Flächen und Körper sicher.")],
            "2": [("[N] erkennt geometrische Figuren, zeichnet sorgfältig und berechnet sie meist richtig.",
                   "[N] erkannte geometrische Figuren, zeichnete sorgfältig und berechnete sie meist richtig.")],
            "3": [("[N] zeichnet geometrische Figuren meist ordentlich; Berechnungen gelingen [ihm] teilweise.",
                   "[N] zeichnete geometrische Figuren meist ordentlich; Berechnungen gelangen [ihm] teilweise.")],
            "4": [("[N] arbeitet mit Geodreieck und Zirkel noch ungenau.",
                   "[N] arbeitete mit Geodreieck und Zirkel noch ungenau.")],
            "5a": [("[N] hat beim Zeichnen und Berechnen geometrischer Figuren große Schwierigkeiten.",
                    "[N] hatte beim Zeichnen und Berechnen geometrischer Figuren große Schwierigkeiten.")],
            "5b": [("[N] kann geometrische Grundformen bisher nicht sicher benennen und zeichnen. Üben mit Modellen wird empfohlen.",
                    "[N] konnte geometrische Grundformen bisher nicht sicher benennen und zeichnen. Üben mit Modellen wurde empfohlen.")]
        ],
        "k.Mathematik.4": [
            "1": [("[N] erkennt Zuordnungen und Gleichungen sicher und stellt sie selbstständig in Tabellen und Diagrammen dar.",
                   "[N] erkannte Zuordnungen und Gleichungen sicher und stellte sie selbstständig in Tabellen und Diagrammen dar.")],
            "2": [("[N] löst Aufgaben zu Zuordnungen, Prozenten und Gleichungen sicher.",
                   "[N] löste Aufgaben zu Zuordnungen, Prozenten und Gleichungen sicher.")],
            "3": [("[N] löst einfache Aufgaben zu Zuordnungen und Gleichungen meist richtig.",
                   "[N] löste einfache Aufgaben zu Zuordnungen und Gleichungen meist richtig.")],
            "4": [("[N] erkennt Zusammenhänge zwischen Größen nur mit Hilfen.",
                   "[N] erkannte Zusammenhänge zwischen Größen nur mit Hilfen.")],
            "5a": [("[N] hat bei Zuordnungen und Gleichungen noch deutliche Lücken.",
                    "[N] hatte bei Zuordnungen und Gleichungen noch deutliche Lücken.")],
            "5b": [("[N] kann einfache Zuordnungen bisher nicht erkennen. Üben mit Tabellen aus dem Alltag wird empfohlen.",
                    "[N] konnte einfache Zuordnungen bisher nicht erkennen. Üben mit Tabellen aus dem Alltag wurde empfohlen.")]
        ],
        "k.Mathematik.5": [
            "1": [("[N] wertet Daten selbstständig aus, stellt sie passend dar und deutet sie sicher.",
                   "[N] wertete Daten selbstständig aus, stellte sie passend dar und deutete sie sicher.")],
            "2": [("[N] liest Diagramme sicher und berechnet Mittelwerte richtig.",
                   "[N] las Diagramme sicher und berechnete Mittelwerte richtig.")],
            "3": [("[N] liest Daten aus Tabellen und Diagrammen meist richtig ab.",
                   "[N] las Daten aus Tabellen und Diagrammen meist richtig ab.")],
            "4": [("[N] erstellt einfache Diagramme mit Unterstützung.",
                   "[N] erstellte einfache Diagramme mit Unterstützung.")],
            "5a": [("[N] hat beim Lesen und Erstellen von Diagrammen noch große Schwierigkeiten.",
                    "[N] hatte beim Lesen und Erstellen von Diagrammen noch große Schwierigkeiten.")],
            "5b": [("[N] kann Daten bisher nicht selbstständig ordnen und darstellen.",
                    "[N] konnte Daten bisher nicht selbstständig ordnen und darstellen.")]
        ],

        // MARK: Englisch
        "k.Englisch.0": [
            "1": [("[N] verfügt über einen umfangreichen Wortschatz und setzt ihn mündlich und schriftlich treffend ein.",
                   "[N] verfügte über einen umfangreichen Wortschatz und setzte ihn mündlich und schriftlich treffend ein.")],
            "2": [("[N] beherrscht den gelernten Wortschatz sicher und wendet ihn passend an.",
                   "[N] beherrschte den gelernten Wortschatz sicher und wandte ihn passend an.")],
            "3": [("[N] kennt den Grundwortschatz und verwendet ihn in vertrauten Situationen.",
                   "[N] kannte den Grundwortschatz und verwendete ihn in vertrauten Situationen.")],
            "4": [("[N] beherrscht den gelernten Wortschatz lückenhaft; regelmäßiges Vokabellernen hilft [ihm].",
                   "[N] beherrschte den gelernten Wortschatz lückenhaft; regelmäßiges Vokabellernen half [ihm].")],
            "5a": [("[N] kennt nur wenige Vokabeln sicher; tägliches Wiederholen in kleinen Portionen wird empfohlen.",
                    "[N] kannte nur wenige Vokabeln sicher; tägliches Wiederholen in kleinen Portionen wurde empfohlen.")],
            "5b": [("[N] verfügt bisher kaum über einen Grundwortschatz. Tägliches Vokabeltraining mit Kontrolle wird empfohlen.",
                    "[N] verfügte bisher kaum über einen Grundwortschatz. Tägliches Vokabeltraining mit Kontrolle wurde empfohlen.")]
        ],
        "k.Englisch.1": [
            "1": [("[N] spricht mit sehr guter Aussprache und natürlicher Betonung.",
                   "[N] sprach mit sehr guter Aussprache und natürlicher Betonung.")],
            "2": [("[N] spricht gut verständlich und mit meist richtiger Aussprache.",
                   "[N] sprach gut verständlich und mit meist richtiger Aussprache.")],
            "3": [("[N] spricht verständlich; bei schwierigen Lauten ist [er] noch unsicher.",
                   "[N] sprach verständlich; bei schwierigen Lauten war [er] noch unsicher.")],
            "4": [("[N] spricht nach Vorbild verständlich, frei aber noch zögerlich.",
                   "[N] sprach nach Vorbild verständlich, frei aber noch zögerlich.")],
            "5a": [("[N] spricht Wörter häufig wie im Deutschen aus; Nachsprechen mit Hörbeispielen wird empfohlen.",
                    "[N] sprach Wörter häufig wie im Deutschen aus; Nachsprechen mit Hörbeispielen wurde empfohlen.")],
            "5b": [("[N] traut sich bisher kaum, Englisch zu sprechen. Kurze, geübte Sätze können [ihm] Sicherheit geben.",
                    "[N] traute sich bisher kaum, Englisch zu sprechen. Kurze, geübte Sätze konnten [ihm] Sicherheit geben.")]
        ],
        "k.Englisch.2": [
            "1": [("[N] wendet die behandelten grammatischen Strukturen sicher und fehlerfrei an.",
                   "[N] wandte die behandelten grammatischen Strukturen sicher und fehlerfrei an.")],
            "2": [("[N] bildet Sätze in den gelernten Zeitformen sicher.",
                   "[N] bildete Sätze in den gelernten Zeitformen sicher.")],
            "3": [("[N] wendet die gelernten Zeitformen in einfachen Sätzen meist richtig an.",
                   "[N] wandte die gelernten Zeitformen in einfachen Sätzen meist richtig an.")],
            "4": [("[N] wendet grammatische Strukturen nur mit Vorlage richtig an.",
                   "[N] wandte grammatische Strukturen nur mit Vorlage richtig an.")],
            "5a": [("[N] ist bei grundlegenden grammatischen Strukturen noch sehr unsicher.",
                    "[N] war bei grundlegenden grammatischen Strukturen noch sehr unsicher.")],
            "5b": [("[N] kann einfache Sätze bisher nicht grammatisch richtig bilden. Üben mit Satzmustern wird empfohlen.",
                    "[N] konnte einfache Sätze bisher nicht grammatisch richtig bilden. Üben mit Satzmustern wurde empfohlen.")]
        ],
        "k.Englisch.3": [
            "1": [("[N] versteht gesprochene und geschriebene Texte auch im Detail sicher.",
                   "[N] verstand gesprochene und geschriebene Texte auch im Detail sicher.")],
            "2": [("[N] entnimmt Hör- und Lesetexten die wichtigen Informationen sicher.",
                   "[N] entnahm Hör- und Lesetexten die wichtigen Informationen sicher.")],
            "3": [("[N] versteht die Hauptaussagen langsam gesprochener Texte.",
                   "[N] verstand die Hauptaussagen langsam gesprochener Texte.")],
            "4": [("[N] versteht Hörtexte nur in Teilen und braucht häufig Wiederholungen.",
                   "[N] verstand Hörtexte nur in Teilen und brauchte häufig Wiederholungen.")],
            "5a": [("[N] versteht nur einzelne Wörter aus Hörtexten; englische Lieder und Videos können helfen.",
                    "[N] verstand nur einzelne Wörter aus Hörtexten; englische Lieder und Videos konnten helfen.")],
            "5b": [("[N] kann einfachen Hörtexten bisher keine Informationen entnehmen.",
                    "[N] konnte einfachen Hörtexten bisher keine Informationen entnehmen.")]
        ],
        "k.Englisch.4": [
            "1": [("[N] schreibt zusammenhängende, abwechslungsreiche Texte mit nur wenigen Fehlern.",
                   "[N] schrieb zusammenhängende, abwechslungsreiche Texte mit nur wenigen Fehlern.")],
            "2": [("[N] verfasst kurze Texte zu vertrauten Themen verständlich und weitgehend richtig.",
                   "[N] verfasste kurze Texte zu vertrauten Themen verständlich und weitgehend richtig.")],
            "3": [("[N] schreibt einfache Sätze zu bekannten Themen; die Schreibweise ist noch nicht immer richtig.",
                   "[N] schrieb einfache Sätze zu bekannten Themen; die Schreibweise war noch nicht immer richtig.")],
            "4": [("[N] schreibt kurze Sätze mit Vorlage; ohne Hilfe gelingt das noch selten.",
                   "[N] schrieb kurze Sätze mit Vorlage; ohne Hilfe gelang das noch selten.")],
            "5a": [("[N] macht beim Schreiben noch sehr viele Fehler; Abschreiben und Üben mit Lösung wird empfohlen.",
                    "[N] machte beim Schreiben noch sehr viele Fehler; Abschreiben und Üben mit Lösung wurde empfohlen.")],
            "5b": [("[N] kann bisher keine verständlichen englischen Sätze schreiben.",
                    "[N] konnte bisher keine verständlichen englischen Sätze schreiben.")]
        ],

        // MARK: Fächer ohne Kompetenzraster ({F} = Fachname)
        "f": [
            "1": [("In {F} zeigt [N] umfassende Kenntnisse und bringt sich mit vielen eigenen Beiträgen ein.",
                   "In {F} zeigte [N] umfassende Kenntnisse und brachte sich mit vielen eigenen Beiträgen ein.")],
            "2": [("In {F} beteiligt sich [N] regelmäßig und mit fundiertem Wissen am Unterricht.",
                   "In {F} beteiligte sich [N] regelmäßig und mit fundiertem Wissen am Unterricht.")],
            "3": [("In {F} kennt [N] die wichtigsten Inhalte und beteiligt sich gelegentlich.",
                   "In {F} kannte [N] die wichtigsten Inhalte und beteiligte sich gelegentlich.")],
            "4": [("In {F} sind die Kenntnisse von [D] lückenhaft; aufmerksameres Mitarbeiten wird empfohlen.",
                   "In {F} waren die Kenntnisse von [D] lückenhaft; aufmerksameres Mitarbeiten wurde empfohlen.")],
            "5a": [("In {F} zeigt [N] nur wenig Einsatz; Lerninhalte sollten regelmäßig wiederholt werden.",
                    "In {F} zeigte [N] nur wenig Einsatz; Lerninhalte sollten regelmäßig wiederholt werden.")],
            "5b": [("In {F} verfügt [N] bisher kaum über Grundkenntnisse. Eine enge Begleitung beim Lernen wird empfohlen.",
                    "In {F} verfügte [N] bisher kaum über Grundkenntnisse. Eine enge Begleitung beim Lernen wurde empfohlen.")]
        ]
    ]

    /// Weitere Kommentare eines Teilbereichs; Deutsch als Zweitsprache nutzt die Kommentare von Deutsch.
    static func weitere(_ tb: String, stufe: String) -> [Paar] {
        let id = tb.replacingOccurrences(of: "k.Deutsch als Zweitsprache.", with: "k.Deutsch.")
        if id.hasPrefix("f.") {
            let f = Zeugnis.fachName(String(id.dropFirst(2)))
            return (weitere["f"]?[stufe] ?? []).map {
                ($0.0.replacingOccurrences(of: "{F}", with: f), $0.1.replacingOccurrences(of: "{F}", with: f))
            }
        }
        return (weitere[id]?[stufe] ?? []) + (weitere2[id]?[stufe] ?? [])
    }
}
