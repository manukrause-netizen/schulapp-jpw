import Foundation

/// Schuleigene Kommentare (Dezember 2026) für Sozial-, Lern- und Arbeitsverhalten und zusätzliches Engagement.
/// Je Teilbereich und Stufe vier Texte (ersetzen alle früheren Bausteine dieser Bereiche).
/// Je Eintrag: (Präsens für Zwischenzeugnis/LEG, Präteritum für Jahres- und Abschlusszeugnis).
extension Bausteine {
    static let verhalten: [String: [String: [Paar]]] = [
        "sv.verantwortung": [
            "1": [
                ("[N] setzt sich mit großem Einsatz für die Klassengemeinschaft ein und ist anderen darin ein Vorbild.",
                 "[N] setzte sich mit großem Einsatz für die Klassengemeinschaft ein und war anderen darin ein Vorbild."),
                ("[N] erkennt von sich aus, wo Hilfe gebraucht wird, und packt ohne Aufforderung mit an.",
                 "[N] erkannte von sich aus, wo Hilfe gebraucht wurde, und packte ohne Aufforderung mit an."),
                ("[N] achtet auf Mitschülerinnen und Mitschüler, denen es nicht gut geht, und bezieht Neue selbstverständlich ein.",
                 "[N] achtete auf Mitschülerinnen und Mitschüler, denen es nicht gut ging, und bezog Neue selbstverständlich ein."),
                ("[N] geht mit Schuleigentum, Leihgeräten und fremden Sachen jederzeit verantwortungsvoll und umsichtig um.",
                 "[N] ging mit Schuleigentum, Leihgeräten und fremden Sachen jederzeit verantwortungsvoll und umsichtig um.")
            ],
            "2": [
                ("[N] trägt durch [sein]e Zuverlässigkeit zu einem geordneten Miteinander in der Klasse bei.",
                 "[N] trug durch [sein]e Zuverlässigkeit zu einem geordneten Miteinander in der Klasse bei."),
                ("[N] erledigt übernommene Klassendienste gewissenhaft und ohne Erinnerung.",
                 "[N] erledigte übernommene Klassendienste gewissenhaft und ohne Erinnerung."),
                ("[N] zeigt sich hilfsbereit und nimmt Rücksicht auf die Bedürfnisse anderer.",
                 "[N] zeigte sich hilfsbereit und nahm Rücksicht auf die Bedürfnisse anderer."),
                ("[N] behandelt Arbeitsmaterial, Tablets und Räume sorgsam.",
                 "[N] behandelte Arbeitsmaterial, Tablets und Räume sorgsam.")
            ],
            "3": [
                ("[N] erledigt übernommene Klassendienste in der Regel zuverlässig.",
                 "[N] erledigte übernommene Klassendienste in der Regel zuverlässig."),
                ("[N] verhält sich gegenüber Mitschülerinnen und Mitschülern meist fair und hilfsbereit.",
                 "[N] verhielt sich gegenüber Mitschülerinnen und Mitschülern meist fair und hilfsbereit."),
                ("[N] hält sich an die Schulordnung; in unbeaufsichtigten Situationen gelingt dies noch nicht immer.",
                 "[N] hielt sich an die Schulordnung; in unbeaufsichtigten Situationen gelang dies noch nicht immer."),
                ("[N] geht mit Material überwiegend sorgfältig um.",
                 "[N] ging mit Material überwiegend sorgfältig um.")
            ],
            "4": [
                ("[N] braucht noch Erinnerungen, um Klassendienste vollständig zu erledigen.",
                 "[N] brauchte noch Erinnerungen, um Klassendienste vollständig zu erledigen."),
                ("[N] lässt sich von anderen gelegentlich zu unüberlegtem Verhalten mitreißen; klare Absprachen geben [ihm] Halt.",
                 "[N] ließ sich von anderen gelegentlich zu unüberlegtem Verhalten mitreißen; klare Absprachen gaben [ihm] Halt."),
                ("[D] gelingt es zunehmend, Rücksicht auf andere zu nehmen; darin wird [er] weiter bestärkt.",
                 "[D] gelang es zunehmend, Rücksicht auf andere zu nehmen; darin wurde [er] weiter bestärkt."),
                ("[N] geht mit Material und Einrichtung nicht immer sorgfältig um; Hinweise darauf nimmt [er] an.",
                 "[N] ging mit Material und Einrichtung nicht immer sorgfältig um; Hinweise darauf nahm [er] an.")
            ],
            "5a": [
                ("[D] fällt es noch schwer, die Folgen [sein]es Verhaltens für andere zu bedenken. Gespräche darüber helfen [ihm].",
                 "[D] fiel es noch schwer, die Folgen [sein]es Verhaltens für andere zu bedenken. Gespräche darüber halfen [ihm]."),
                ("[N] hält sich bisher nur unter Aufsicht an die Schulordnung. Ein gemeinsamer Verhaltensplan wird empfohlen.",
                 "[N] hielt sich bisher nur unter Aufsicht an die Schulordnung. Ein gemeinsamer Verhaltensplan wurde empfohlen."),
                ("[N] übernimmt Pflichten für die Klasse bisher nur nach mehrfacher Aufforderung; eine überschaubare feste Aufgabe kann [ihm] helfen.",
                 "[N] übernahm Pflichten für die Klasse bisher nur nach mehrfacher Aufforderung; eine überschaubare feste Aufgabe konnte [ihm] helfen."),
                ("[D] gelingt es noch selten, Rücksicht auf die Bedürfnisse anderer zu nehmen. Lob für gelungene Situationen stärkt [ihn].",
                 "[D] gelang es noch selten, Rücksicht auf die Bedürfnisse anderer zu nehmen. Lob für gelungene Situationen stärkte [ihn].")
            ],
            "5b": [
                ("[N] verstößt bisher häufig gegen die Schulordnung. Ein regelmäßiger Austausch zwischen Elternhaus und Klassenleitung ist notwendig.",
                 "[N] verstieß bisher häufig gegen die Schulordnung. Ein regelmäßiger Austausch zwischen Elternhaus und Klassenleitung war notwendig."),
                ("[N] beeinträchtigt durch [sein] Verhalten bisher oft das Lernen der Klasse. Ein schriftlicher Verhaltensvertrag mit erreichbaren Zielen wird empfohlen.",
                 "[N] beeinträchtigte durch [sein] Verhalten bisher oft das Lernen der Klasse. Ein schriftlicher Verhaltensvertrag mit erreichbaren Zielen wurde empfohlen."),
                ("[N] geht mit fremdem Eigentum bisher noch nicht sorgsam um. Klare Regeln und eine enge Begleitung sind notwendig.",
                 "[N] ging mit fremdem Eigentum bisher noch nicht sorgsam um. Klare Regeln und eine enge Begleitung waren notwendig."),
                ("[D] gelingt es noch nicht, sich in die Klassengemeinschaft einzufügen. Die Unterstützung durch die Jugendsozialarbeit an der Schule wird empfohlen.",
                 "[D] gelang es noch nicht, sich in die Klassengemeinschaft einzufügen. Die Unterstützung durch die Jugendsozialarbeit an der Schule wurde empfohlen.")
            ]
        ],
        "sv.kooperation": [
            "1": [
                ("[N] übernimmt in Gruppenarbeiten gern die Leitung, verteilt Aufgaben gerecht und achtet darauf, dass alle beteiligt sind.",
                 "[N] übernahm in Gruppenarbeiten gern die Leitung, verteilte Aufgaben gerecht und achtete darauf, dass alle beteiligt waren."),
                ("[N] arbeitet mit allen Mitschülerinnen und Mitschülern gleichermaßen gut zusammen, unabhängig von Freundschaften.",
                 "[N] arbeitete mit allen Mitschülerinnen und Mitschülern gleichermaßen gut zusammen, unabhängig von Freundschaften."),
                ("[N] bringt die Stärken anderer zur Geltung und trägt so wesentlich zu gelungenen Gruppenergebnissen bei.",
                 "[N] brachte die Stärken anderer zur Geltung und trug so wesentlich zu gelungenen Gruppenergebnissen bei."),
                ("[N] hält sich in Projekten zuverlässig an Absprachen und ist für die Gruppe ein verlässlicher Partner.",
                 "[N] hielt sich in Projekten zuverlässig an Absprachen und war für die Gruppe ein verlässlicher Partner.")
            ],
            "2": [
                ("[N] übernimmt in Gruppenarbeiten bereitwillig die Aufgaben, die [ihm] zugeteilt werden, und erledigt sie sorgfältig.",
                 "[N] übernahm in Gruppenarbeiten bereitwillig die Aufgaben, die [ihm] zugeteilt wurden, und erledigte sie sorgfältig."),
                ("[N] bringt eigene Vorschläge in die Gruppe ein und akzeptiert auch die Ideen anderer.",
                 "[N] brachte eigene Vorschläge in die Gruppe ein und akzeptierte auch die Ideen anderer."),
                ("[N] arbeitet in wechselnden Teams zielstrebig an gemeinsamen Ergebnissen mit.",
                 "[N] arbeitete in wechselnden Teams zielstrebig an gemeinsamen Ergebnissen mit."),
                ("[N] bietet schwächeren Mitschülerinnen und Mitschülern von sich aus Hilfe an.",
                 "[N] bot schwächeren Mitschülerinnen und Mitschülern von sich aus Hilfe an.")
            ],
            "3": [
                ("[N] beteiligt sich an Gruppenarbeiten, wenn die Rollen klar festgelegt sind.",
                 "[N] beteiligte sich an Gruppenarbeiten, wenn die Rollen klar festgelegt waren."),
                ("[N] hilft anderen, wenn [er] darum gebeten wird.",
                 "[N] half anderen, wenn [er] darum gebeten wurde."),
                ("[N] bringt sich in Partnerarbeiten gut ein; in größeren Gruppen hält [er] sich eher zurück.",
                 "[N] brachte sich in Partnerarbeiten gut ein; in größeren Gruppen hielt [er] sich eher zurück."),
                ("[N] hält Absprachen in der Gruppe meist ein.",
                 "[N] hielt Absprachen in der Gruppe meist ein.")
            ],
            "4": [
                ("[N] möchte in Gruppenarbeiten häufig die eigenen Vorstellungen durchsetzen; das Eingehen auf andere übt [er] noch.",
                 "[N] wollte in Gruppenarbeiten häufig die eigenen Vorstellungen durchsetzen; das Eingehen auf andere übte [er] noch."),
                ("[N] lässt sich in Gruppenarbeiten leicht ablenken und braucht Erinnerungen an die gemeinsame Aufgabe.",
                 "[N] ließ sich in Gruppenarbeiten leicht ablenken und brauchte Erinnerungen an die gemeinsame Aufgabe."),
                ("[N] arbeitet bevorzugt mit Freundinnen und Freunden zusammen; mit anderen gelingt die Zusammenarbeit noch nicht immer.",
                 "[N] arbeitete bevorzugt mit Freundinnen und Freunden zusammen; mit anderen gelang die Zusammenarbeit noch nicht immer."),
                ("[D] gelingt die Zusammenarbeit in festen Paaren besser als in größeren Gruppen.",
                 "[D] gelang die Zusammenarbeit in festen Paaren besser als in größeren Gruppen.")
            ],
            "5a": [
                ("[N] trägt bisher wenig zu gemeinsamen Ergebnissen bei. Eine klar umrissene eigene Teilaufgabe kann [ihm] helfen.",
                 "[N] trug bisher wenig zu gemeinsamen Ergebnissen bei. Eine klar umrissene eigene Teilaufgabe konnte [ihm] helfen."),
                ("[D] fällt es noch schwer, Kompromisse in der Gruppe einzugehen. Das Üben von Gesprächsregeln in der Gruppe wird empfohlen.",
                 "[D] fiel es noch schwer, Kompromisse in der Gruppe einzugehen. Das Üben von Gesprächsregeln in der Gruppe wurde empfohlen."),
                ("[N] hält sich bisher selten an Absprachen in der Gruppe; regelmäßige Zwischenkontrollen unterstützen [ihn].",
                 "[N] hielt sich bisher selten an Absprachen in der Gruppe; regelmäßige Zwischenkontrollen unterstützten [ihn]."),
                ("[N] zieht sich bei Gruppenarbeiten häufig zurück. Ermutigung und kleine Erfolgserlebnisse im Team werden empfohlen.",
                 "[N] zog sich bei Gruppenarbeiten häufig zurück. Ermutigung und kleine Erfolgserlebnisse im Team wurden empfohlen.")
            ],
            "5b": [
                ("[N] stört Gruppenarbeiten bisher häufig. Es wird empfohlen, zunächst in Einzel- oder Partnerarbeit mit klaren Regeln zu arbeiten.",
                 "[N] störte Gruppenarbeiten bisher häufig. Es wurde empfohlen, zunächst in Einzel- oder Partnerarbeit mit klaren Regeln zu arbeiten."),
                ("[D] gelingt es noch nicht, Aufgaben im Team zu übernehmen. Ein schrittweiser Aufbau mit einem festen Partner ist notwendig.",
                 "[D] gelang es noch nicht, Aufgaben im Team zu übernehmen. Ein schrittweiser Aufbau mit einem festen Partner war notwendig."),
                ("[N] grenzt andere bei der Zusammenarbeit bisher häufig aus. Gespräche über ein faires Miteinander sind notwendig.",
                 "[N] grenzte andere bei der Zusammenarbeit bisher häufig aus. Gespräche über ein faires Miteinander waren notwendig."),
                ("[N] lässt sich bisher kaum auf gemeinsame Aufgaben ein. Eine enge Begleitung durch die Lehrkraft wird empfohlen.",
                 "[N] ließ sich bisher kaum auf gemeinsame Aufgaben ein. Eine enge Begleitung durch die Lehrkraft wurde empfohlen.")
            ]
        ],
        "sv.kommunikation": [
            "1": [
                ("[N] vertritt [sein]e Meinung sicher und sachlich und lässt auch andere Sichtweisen gelten.",
                 "[N] vertrat [sein]e Meinung sicher und sachlich und ließ auch andere Sichtweisen gelten."),
                ("[N] leitet Klassengespräche umsichtig und achtet darauf, dass alle zu Wort kommen.",
                 "[N] leitete Klassengespräche umsichtig und achtete darauf, dass alle zu Wort kamen."),
                ("[N] tritt Erwachsenen gegenüber stets höflich und selbstbewusst auf.",
                 "[N] trat Erwachsenen gegenüber stets höflich und selbstbewusst auf."),
                ("[N] äußert Kritik freundlich und begründet; damit trägt [er] zu einem offenen Gesprächsklima bei.",
                 "[N] äußerte Kritik freundlich und begründet; damit trug [er] zu einem offenen Gesprächsklima bei.")
            ],
            "2": [
                ("[N] hört aufmerksam zu und fragt nach, wenn [er] etwas nicht verstanden hat.",
                 "[N] hörte aufmerksam zu und fragte nach, wenn [er] etwas nicht verstanden hatte."),
                ("[N] wählt im Umgang mit Erwachsenen und Mitschülern einen angemessenen und freundlichen Ton.",
                 "[N] wählte im Umgang mit Erwachsenen und Mitschülern einen angemessenen und freundlichen Ton."),
                ("[N] bringt [sein]e Anliegen ruhig und verständlich vor.",
                 "[N] brachte [sein]e Anliegen ruhig und verständlich vor."),
                ("[N] beteiligt sich am Klassenrat mit sachlichen Beiträgen.",
                 "[N] beteiligte sich am Klassenrat mit sachlichen Beiträgen.")
            ],
            "3": [
                ("[N] äußert [sein]e Meinung, wenn [er] direkt angesprochen wird.",
                 "[N] äußerte [sein]e Meinung, wenn [er] direkt angesprochen wurde."),
                ("[N] hält sich im Unterrichtsgespräch an die Gesprächsregeln; in freien Phasen fällt [ihm] dies noch schwerer.",
                 "[N] hielt sich im Unterrichtsgespräch an die Gesprächsregeln; in freien Phasen fiel [ihm] dies noch schwerer."),
                ("[N] spricht meist höflich mit anderen; in aufgeregten Momenten wird [sein] Ton gelegentlich zu laut.",
                 "[N] sprach meist höflich mit anderen; in aufgeregten Momenten wurde [sein] Ton gelegentlich zu laut."),
                ("[N] hört anderen zu, geht aber noch selten auf ihre Beiträge ein.",
                 "[N] hörte anderen zu, ging aber noch selten auf ihre Beiträge ein.")
            ],
            "4": [
                ("[N] ruft häufig dazwischen; ein vereinbartes Zeichen hilft [ihm], sich zu melden.",
                 "[N] rief häufig dazwischen; ein vereinbartes Zeichen half [ihm], sich zu melden."),
                ("[N] äußert sich im Unterricht nur selten; Ermutigung hilft [ihm], [sein]e Gedanken mitzuteilen.",
                 "[N] äußerte sich im Unterricht nur selten; Ermutigung half [ihm], [sein]e Gedanken mitzuteilen."),
                ("[N] findet gegenüber Mitschülern nicht immer die passenden Worte; auf Hinweise reagiert [er] einsichtig.",
                 "[N] fand gegenüber Mitschülern nicht immer die passenden Worte; auf Hinweise reagierte [er] einsichtig."),
                ("[D] gelingt es mit Unterstützung zunehmend, Anliegen ruhig und sachlich vorzubringen.",
                 "[D] gelang es mit Unterstützung zunehmend, Anliegen ruhig und sachlich vorzubringen.")
            ],
            "5a": [
                ("[N] unterbricht andere bisher häufig. Das gemeinsame Einüben von Gesprächsregeln wird empfohlen.",
                 "[N] unterbrach andere bisher häufig. Das gemeinsame Einüben von Gesprächsregeln wurde empfohlen."),
                ("[D] fällt es noch schwer, gegenüber Erwachsenen einen angemessenen Ton zu finden. Regelmäßige Rückmeldungen helfen [ihm].",
                 "[D] fiel es noch schwer, gegenüber Erwachsenen einen angemessenen Ton zu finden. Regelmäßige Rückmeldungen halfen [ihm]."),
                ("[N] traut sich bisher kaum, vor der Klasse zu sprechen. Gespräche in kleinen Gruppen können [ihn] stärken.",
                 "[N] traute sich bisher kaum, vor der Klasse zu sprechen. Gespräche in kleinen Gruppen konnten [ihn] stärken."),
                ("[N] verwendet gegenüber Mitschülern bisher oft verletzende Ausdrücke; darauf wird [er] weiterhin hingewiesen.",
                 "[N] verwendete gegenüber Mitschülern bisher oft verletzende Ausdrücke; darauf wurde [er] wiederholt hingewiesen.")
            ],
            "5b": [
                ("[N] äußert sich gegenüber anderen bisher häufig respektlos. Ein gemeinsames Gespräch mit den Erziehungsberechtigten ist notwendig.",
                 "[N] äußerte sich gegenüber anderen bisher häufig respektlos. Ein gemeinsames Gespräch mit den Erziehungsberechtigten war notwendig."),
                ("[D] gelingt es noch nicht, Gesprächsregeln einzuhalten. Feste Regeln mit täglicher Rückmeldung werden empfohlen.",
                 "[D] gelang es noch nicht, Gesprächsregeln einzuhalten. Feste Regeln mit täglicher Rückmeldung wurden empfohlen."),
                ("[N] verweigert im Gespräch mit Lehrkräften bisher oft die Antwort. Vertrauensbildende Einzelgespräche werden empfohlen.",
                 "[N] verweigerte im Gespräch mit Lehrkräften bisher oft die Antwort. Vertrauensbildende Einzelgespräche wurden empfohlen."),
                ("[N] beleidigt Mitschülerinnen und Mitschüler bisher häufig, auch über digitale Medien. Ein Gespräch mit Klassenleitung und Erziehungsberechtigten ist notwendig.",
                 "[N] beleidigte Mitschülerinnen und Mitschüler bisher häufig, auch über digitale Medien. Ein Gespräch mit Klassenleitung und Erziehungsberechtigten war notwendig.")
            ]
        ],
        "sv.konflikt": [
            "1": [
                ("[N] erkennt Konflikte früh und trägt durch umsichtiges Verhalten dazu bei, dass sie sich nicht zuspitzen.",
                 "[N] erkannte Konflikte früh und trug durch umsichtiges Verhalten dazu bei, dass sie sich nicht zuspitzten."),
                ("[N] setzt sich mutig für Mitschülerinnen und Mitschüler ein, die ungerecht behandelt werden.",
                 "[N] setzte sich mutig für Mitschülerinnen und Mitschüler ein, die ungerecht behandelt wurden."),
                ("[N] bleibt auch bei Kritik gelassen und nutzt sie, um [sein] Verhalten zu überdenken.",
                 "[N] blieb auch bei Kritik gelassen und nutzte sie, um [sein] Verhalten zu überdenken."),
                ("[N] vermittelt bei Streitigkeiten fair und wird dafür in der Klasse sehr geschätzt.",
                 "[N] vermittelte bei Streitigkeiten fair und wurde dafür in der Klasse sehr geschätzt.")
            ],
            "2": [
                ("[N] spricht Probleme offen an und bemüht sich um eine faire Lösung.",
                 "[N] sprach Probleme offen an und bemühte sich um eine faire Lösung."),
                ("[N] kann eigene Fehler einsehen und entschuldigt sich von sich aus.",
                 "[N] konnte eigene Fehler einsehen und entschuldigte sich von sich aus."),
                ("[N] lässt sich von Streitigkeiten anderer nicht mitreißen.",
                 "[N] ließ sich von Streitigkeiten anderer nicht mitreißen."),
                ("[N] akzeptiert Entscheidungen, auch wenn sie nicht [sein]en Wünschen entsprechen.",
                 "[N] akzeptierte Entscheidungen, auch wenn sie nicht [sein]en Wünschen entsprachen.")
            ],
            "3": [
                ("[N] sieht eigene Fehler nach einem klärenden Gespräch meist ein.",
                 "[N] sah eigene Fehler nach einem klärenden Gespräch meist ein."),
                ("[N] holt sich bei Streit Hilfe bei Lehrkräften oder Streitschlichtern.",
                 "[N] holte sich bei Streit Hilfe bei Lehrkräften oder Streitschlichtern."),
                ("[N] reagiert auf Kritik zunächst empfindlich, kann sie nach kurzer Zeit aber annehmen.",
                 "[N] reagierte auf Kritik zunächst empfindlich, konnte sie nach kurzer Zeit aber annehmen."),
                ("[N] hält vereinbarte Lösungen nach einem Streit in der Regel ein.",
                 "[N] hielt vereinbarte Lösungen nach einem Streit in der Regel ein.")
            ],
            "4": [
                ("[N] lässt sich bei Auseinandersetzungen leicht provozieren; eine kurze Auszeit hilft [ihm], sich zu beruhigen.",
                 "[N] ließ sich bei Auseinandersetzungen leicht provozieren; eine kurze Auszeit half [ihm], sich zu beruhigen."),
                ("[D] fällt es noch schwer, eigene Anteile an einem Streit zu erkennen; im Gespräch gelingt dies zunehmend.",
                 "[D] fiel es noch schwer, eigene Anteile an einem Streit zu erkennen; im Gespräch gelang dies zunehmend."),
                ("[N] reagiert auf Kritik noch häufig mit Rückzug; ermutigende Rückmeldungen stärken [ihn].",
                 "[N] reagierte auf Kritik noch häufig mit Rückzug; ermutigende Rückmeldungen stärkten [ihn]."),
                ("[N] mischt sich gelegentlich in Streitigkeiten anderer ein; Hinweise darauf nimmt [er] an.",
                 "[N] mischte sich gelegentlich in Streitigkeiten anderer ein; Hinweise darauf nahm [er] an.")
            ],
            "5a": [
                ("[N] reagiert in Konfliktsituationen bisher häufig aufbrausend. Das Einüben von Strategien zur Selbstberuhigung wird empfohlen.",
                 "[N] reagierte in Konfliktsituationen bisher häufig aufbrausend. Das Einüben von Strategien zur Selbstberuhigung wurde empfohlen."),
                ("[D] fällt es noch schwer, Kritik anzunehmen. Ruhige Einzelgespräche helfen [ihm], Rückmeldungen zu verstehen.",
                 "[D] fiel es noch schwer, Kritik anzunehmen. Ruhige Einzelgespräche halfen [ihm], Rückmeldungen zu verstehen."),
                ("[N] hält vereinbarte Lösungen nach einem Streit bisher selten ein. Schriftliche Vereinbarungen werden empfohlen.",
                 "[N] hielt vereinbarte Lösungen nach einem Streit bisher selten ein. Schriftliche Vereinbarungen wurden empfohlen."),
                ("[N] ist häufig in Auseinandersetzungen verwickelt. Ein Training zum fairen Umgang mit Konflikten wird empfohlen.",
                 "[N] war häufig in Auseinandersetzungen verwickelt. Ein Training zum fairen Umgang mit Konflikten wurde empfohlen.")
            ],
            "5b": [
                ("[N] wendet bei Konflikten bisher wiederholt körperliche Gewalt an. Eine enge Zusammenarbeit von Elternhaus, Schule und Jugendsozialarbeit ist notwendig.",
                 "[N] wendete bei Konflikten bisher wiederholt körperliche Gewalt an. Eine enge Zusammenarbeit von Elternhaus, Schule und Jugendsozialarbeit war notwendig."),
                ("[N] provoziert Mitschülerinnen und Mitschüler bisher häufig. Ein Verhaltensvertrag mit täglicher Rückmeldung wird empfohlen.",
                 "[N] provozierte Mitschülerinnen und Mitschüler bisher häufig. Ein Verhaltensvertrag mit täglicher Rückmeldung wurde empfohlen."),
                ("[D] gelingt es noch nicht, Kritik anzunehmen; Gespräche bricht [er] oft ab. Die Beratung durch die Schulpsychologin oder den Schulpsychologen wird empfohlen.",
                 "[D] gelang es noch nicht, Kritik anzunehmen; Gespräche brach [er] oft ab. Die Beratung durch die Schulpsychologin oder den Schulpsychologen wurde empfohlen."),
                ("[N] setzt sich in Streitsituationen bisher meist rücksichtslos durch. Regelmäßige Gespräche über ein faires Miteinander sind notwendig.",
                 "[N] setzte sich in Streitsituationen bisher meist rücksichtslos durch. Regelmäßige Gespräche über ein faires Miteinander waren notwendig.")
            ]
        ],
        "lav.interesse": [
            "1": [
                ("[N] ist außerordentlich lernbereit und stellt sich auch schwierigen Aufgaben mit großem Ehrgeiz.",
                 "[N] war außerordentlich lernbereit und stellte sich auch schwierigen Aufgaben mit großem Ehrgeiz."),
                ("[N] übernimmt freiwillig Zusatzaufgaben und Referate und gestaltet diese mit viel Engagement.",
                 "[N] übernahm freiwillig Zusatzaufgaben und Referate und gestaltete diese mit viel Engagement."),
                ("[N] bereichert den Unterricht durch eigene Erfahrungen, Fragen und Ideen.",
                 "[N] bereicherte den Unterricht durch eigene Erfahrungen, Fragen und Ideen."),
                ("[N] zeigt in allen Fächern eine gleichbleibend hohe Leistungsbereitschaft.",
                 "[N] zeigte in allen Fächern eine gleichbleibend hohe Leistungsbereitschaft.")
            ],
            "2": [
                ("[N] geht neue Themen mit Neugier an und arbeitet engagiert mit.",
                 "[N] ging neue Themen mit Neugier an und arbeitete engagiert mit."),
                ("[N] beteiligt sich regelmäßig und mit treffenden Beiträgen am Unterrichtsgespräch.",
                 "[N] beteiligte sich regelmäßig und mit treffenden Beiträgen am Unterrichtsgespräch."),
                ("[N] zeigt eine erfreuliche Anstrengungsbereitschaft und gibt auch bei Schwierigkeiten nicht auf.",
                 "[N] zeigte eine erfreuliche Anstrengungsbereitschaft und gab auch bei Schwierigkeiten nicht auf."),
                ("[N] zeigt besonderes Interesse an praktischen Aufgaben und bringt sich dort mit viel Einsatz ein.",
                 "[N] zeigte besonderes Interesse an praktischen Aufgaben und brachte sich dort mit viel Einsatz ein.")
            ],
            "3": [
                ("[N] arbeitet bei Themen, die [ihn] ansprechen, interessiert und ausdauernd mit.",
                 "[N] arbeitete bei Themen, die [ihn] ansprachen, interessiert und ausdauernd mit."),
                ("[N] beteiligt sich vor allem in praktischen Phasen engagiert; im Unterrichtsgespräch hält [er] sich eher zurück.",
                 "[N] beteiligte sich vor allem in praktischen Phasen engagiert; im Unterrichtsgespräch hielt [er] sich eher zurück."),
                ("[N] ist grundsätzlich lernbereit; [sein]e Mitarbeit schwankt jedoch noch von Tag zu Tag.",
                 "[N] war grundsätzlich lernbereit; [sein]e Mitarbeit schwankte jedoch noch von Tag zu Tag."),
                ("[N] meldet sich zunehmend häufiger; diese positive Entwicklung sollte [er] fortsetzen.",
                 "[N] meldete sich zunehmend häufiger; diese positive Entwicklung sollte [er] fortsetzen.")
            ],
            "4": [
                ("[N] arbeitet im Unterricht nur zeitweise mit; Lob und Rückmeldungen zu kleinen Fortschritten motivieren [ihn].",
                 "[N] arbeitete im Unterricht nur zeitweise mit; Lob und Rückmeldungen zu kleinen Fortschritten motivierten [ihn]."),
                ("[N] lässt sich für neue Themen gewinnen, verliert das Interesse aber bald wieder.",
                 "[N] ließ sich für neue Themen gewinnen, verlor das Interesse aber bald wieder."),
                ("[N] arbeitet vor allem dann mit, wenn [er] direkt angesprochen wird.",
                 "[N] arbeitete vor allem dann mit, wenn [er] direkt angesprochen wurde."),
                ("[N] strengt sich vor allem vor Leistungsnachweisen an; eine gleichmäßige Mitarbeit wird empfohlen.",
                 "[N] strengte sich vor allem vor Leistungsnachweisen an; eine gleichmäßige Mitarbeit wurde empfohlen.")
            ],
            "5a": [
                ("[N] lässt sich bisher kaum für Unterrichtsinhalte begeistern. Abwechslungsreiche, praxisnahe Aufgaben können [ihn] motivieren.",
                 "[N] ließ sich bisher kaum für Unterrichtsinhalte begeistern. Abwechslungsreiche, praxisnahe Aufgaben konnten [ihn] motivieren."),
                ("[N] ist bisher wenig bereit, sich bei Schwierigkeiten anzustrengen. Kleine, überschaubare Ziele werden empfohlen.",
                 "[N] war bisher wenig bereit, sich bei Schwierigkeiten anzustrengen. Kleine, überschaubare Ziele wurden empfohlen."),
                ("[N] beteiligt sich nur nach mehrfacher Aufforderung am Unterricht. Eine regelmäßige Rückmeldung über [sein]e Mitarbeit wird empfohlen.",
                 "[N] beteiligte sich nur nach mehrfacher Aufforderung am Unterricht. Eine regelmäßige Rückmeldung über [sein]e Mitarbeit wurde empfohlen."),
                ("[N] nutzt die Unterrichtszeit bisher kaum für das eigene Lernen. Gemeinsam vereinbarte Wochenziele können [ihm] helfen.",
                 "[N] nutzte die Unterrichtszeit bisher kaum für das eigene Lernen. Gemeinsam vereinbarte Wochenziele konnten [ihm] helfen.")
            ],
            "5b": [
                ("[N] zeigt bisher keine Bereitschaft, im Unterricht mitzuarbeiten. Ein Gespräch über Ziele und Perspektiven mit den Erziehungsberechtigten ist notwendig.",
                 "[N] zeigte bisher keine Bereitschaft, im Unterricht mitzuarbeiten. Ein Gespräch über Ziele und Perspektiven mit den Erziehungsberechtigten war notwendig."),
                ("[N] lässt Leistungsnachweise und Arbeitsaufträge bisher häufig unbearbeitet. Eine enge Begleitung durch Elternhaus und Schule ist notwendig.",
                 "[N] ließ Leistungsnachweise und Arbeitsaufträge bisher häufig unbearbeitet. Eine enge Begleitung durch Elternhaus und Schule war notwendig."),
                ("[N] ist bisher kaum zur Mitarbeit zu bewegen. Ein Lernvertrag mit erreichbaren Zielen und regelmäßiger Rückmeldung wird empfohlen.",
                 "[N] war bisher kaum zur Mitarbeit zu bewegen. Ein Lernvertrag mit erreichbaren Zielen und regelmäßiger Rückmeldung wurde empfohlen."),
                ("[N] arbeitet bisher kaum auf den Abschluss hin. Eine Beratung durch die Berufsberatung und die Klassenleitung wird dringend empfohlen.",
                 "[N] arbeitete bisher kaum auf den Abschluss hin. Eine Beratung durch die Berufsberatung und die Klassenleitung wurde dringend empfohlen.")
            ]
        ],
        "lav.konzentration": [
            "1": [
                ("[N] arbeitet auch bei umfangreichen Aufgaben gleichbleibend konzentriert und sorgfältig.",
                 "[N] arbeitete auch bei umfangreichen Aufgaben gleichbleibend konzentriert und sorgfältig."),
                ("[N] folgt dem Unterricht stets aufmerksam und erfasst Arbeitsaufträge sofort.",
                 "[N] folgte dem Unterricht stets aufmerksam und erfasste Arbeitsaufträge sofort."),
                ("[N] bleibt auch bei schwierigen Aufgaben geduldig und sucht beharrlich nach Lösungen.",
                 "[N] blieb auch bei schwierigen Aufgaben geduldig und suchte beharrlich nach Lösungen."),
                ("[N] arbeitet zügig und zugleich genau; [sein]e Ergebnisse sind fast immer vollständig und fehlerfrei.",
                 "[N] arbeitete zügig und zugleich genau; [sein]e Ergebnisse waren fast immer vollständig und fehlerfrei.")
            ],
            "2": [
                ("[N] folgt dem Unterricht aufmerksam und kann sich auch über längere Zeit konzentrieren.",
                 "[N] folgte dem Unterricht aufmerksam und konnte sich auch über längere Zeit konzentrieren."),
                ("[N] arbeitet in einem guten Tempo und bringt begonnene Aufgaben zu Ende.",
                 "[N] arbeitete in einem guten Tempo und brachte begonnene Aufgaben zu Ende."),
                ("[N] lässt sich von Unruhe in der Klasse kaum ablenken.",
                 "[N] ließ sich von Unruhe in der Klasse kaum ablenken."),
                ("[N] arbeitet sorgfältig und überprüft [sein]e Ergebnisse meist von sich aus.",
                 "[N] arbeitete sorgfältig und überprüfte [sein]e Ergebnisse meist von sich aus.")
            ],
            "3": [
                ("[N] arbeitet in ruhiger Umgebung konzentriert; bei Unruhe lässt [sein]e Aufmerksamkeit nach.",
                 "[N] arbeitete in ruhiger Umgebung konzentriert; bei Unruhe ließ [sein]e Aufmerksamkeit nach."),
                ("[N] arbeitet meist sorgfältig, manchmal aber zu langsam, um Aufgaben in der vorgesehenen Zeit zu beenden.",
                 "[N] arbeitete meist sorgfältig, manchmal aber zu langsam, um Aufgaben in der vorgesehenen Zeit zu beenden."),
                ("[N] beginnt Aufgaben motiviert; bei längeren Arbeitsphasen braucht [er] gelegentlich eine Erinnerung.",
                 "[N] begann Aufgaben motiviert; bei längeren Arbeitsphasen brauchte [er] gelegentlich eine Erinnerung."),
                ("[N] arbeitet zügig, sollte aber auf mehr Genauigkeit achten.",
                 "[N] arbeitete zügig, sollte aber auf mehr Genauigkeit achten.")
            ],
            "4": [
                ("[N] lässt sich von Mitschülerinnen und Mitschülern leicht ablenken; ein Platz mit wenig Ablenkung unterstützt [ihn].",
                 "[N] ließ sich von Mitschülerinnen und Mitschülern leicht ablenken; ein Platz mit wenig Ablenkung unterstützte [ihn]."),
                ("[N] arbeitet häufig zu schnell und dadurch fehlerhaft; eine abschließende Kontrolle wird empfohlen.",
                 "[N] arbeitete häufig zu schnell und dadurch fehlerhaft; eine abschließende Kontrolle wurde empfohlen."),
                ("[N] braucht häufig Erinnerungen, um bei der Aufgabe zu bleiben.",
                 "[N] brauchte häufig Erinnerungen, um bei der Aufgabe zu bleiben."),
                ("[N] verliert bei längeren Aufgaben bald die Ausdauer; eine Aufteilung in Teilschritte hilft [ihm].",
                 "[N] verlor bei längeren Aufgaben bald die Ausdauer; eine Aufteilung in Teilschritte half [ihm].")
            ],
            "5a": [
                ("[N] folgt dem Unterricht bisher nur kurze Zeit aufmerksam. Kurze Arbeitsphasen mit Bewegungspausen werden empfohlen.",
                 "[N] folgte dem Unterricht bisher nur kurze Zeit aufmerksam. Kurze Arbeitsphasen mit Bewegungspausen wurden empfohlen."),
                ("[N] beendet Aufgaben bisher selten in der vorgesehenen Zeit. Ein Zeitplan für Teilschritte kann [ihm] helfen.",
                 "[N] beendete Aufgaben bisher selten in der vorgesehenen Zeit. Ein Zeitplan für Teilschritte konnte [ihm] helfen."),
                ("[N] lässt sich bisher häufig durch Nebenbeschäftigungen ablenken. Ein aufgeräumter Arbeitsplatz wird empfohlen.",
                 "[N] ließ sich bisher häufig durch Nebenbeschäftigungen ablenken. Ein aufgeräumter Arbeitsplatz wurde empfohlen."),
                ("[N] gibt bei Schwierigkeiten bisher schnell auf. Ermutigung und das Feiern kleiner Erfolge können [sein]e Ausdauer stärken.",
                 "[N] gab bei Schwierigkeiten bisher schnell auf. Ermutigung und das Feiern kleiner Erfolge konnten [sein]e Ausdauer stärken.")
            ],
            "5b": [
                ("[N] kann dem Unterricht bisher kaum folgen, da [er] sich sehr leicht ablenken lässt. Ein Beratungsgespräch mit der Schulpsychologie wird empfohlen.",
                 "[N] konnte dem Unterricht bisher kaum folgen, da [er] sich sehr leicht ablenken ließ. Ein Beratungsgespräch mit der Schulpsychologie wurde empfohlen."),
                ("[N] bricht Arbeitsaufträge bisher fast immer vorzeitig ab. Eine enge Begleitung mit regelmäßigen Zwischenkontrollen ist notwendig.",
                 "[N] brach Arbeitsaufträge bisher fast immer vorzeitig ab. Eine enge Begleitung mit regelmäßigen Zwischenkontrollen war notwendig."),
                ("[N] beschäftigt sich im Unterricht bisher überwiegend mit anderen Dingen. Klare Absprachen zwischen Elternhaus und Schule sind notwendig.",
                 "[N] beschäftigte sich im Unterricht bisher überwiegend mit anderen Dingen. Klare Absprachen zwischen Elternhaus und Schule waren notwendig."),
                ("[D] gelingt es noch nicht, Aufgaben auch nur in kurzen Phasen selbstständig zu bearbeiten. Ein individueller Arbeitsplan mit kleinen Schritten wird empfohlen.",
                 "[D] gelang es noch nicht, Aufgaben auch nur in kurzen Phasen selbstständig zu bearbeiten. Ein individueller Arbeitsplan mit kleinen Schritten wurde empfohlen.")
            ]
        ],
        "lav.organisation": [
            "1": [
                ("[N] organisiert [sein]e Arbeit vorbildlich und bereitet sich selbstständig und gründlich auf Leistungsnachweise vor.",
                 "[N] organisierte [sein]e Arbeit vorbildlich und bereitete sich selbstständig und gründlich auf Leistungsnachweise vor."),
                ("[N] nutzt Wochenpläne und offene Lernphasen äußerst zielstrebig und erledigt alle Aufgaben vollständig.",
                 "[N] nutzte Wochenpläne und offene Lernphasen äußerst zielstrebig und erledigte alle Aufgaben vollständig."),
                ("[N] führt [sein]e Hefte und Mappen übersichtlich, vollständig und mit großer Sorgfalt.",
                 "[N] führte [sein]e Hefte und Mappen übersichtlich, vollständig und mit großer Sorgfalt."),
                ("[N] setzt das Tablet und digitale Werkzeuge sicher und zielgerichtet für das eigene Lernen ein.",
                 "[N] setzte das Tablet und digitale Werkzeuge sicher und zielgerichtet für das eigene Lernen ein.")
            ],
            "2": [
                ("[N] fertigt Hausaufgaben regelmäßig und sorgfältig an.",
                 "[N] fertigte Hausaufgaben regelmäßig und sorgfältig an."),
                ("[N] hat Arbeitsmaterial in der Regel vollständig dabei und hält [sein]en Arbeitsplatz in Ordnung.",
                 "[N] hatte Arbeitsmaterial in der Regel vollständig dabei und hielt [sein]en Arbeitsplatz in Ordnung."),
                ("[N] teilt sich die Arbeitszeit sinnvoll ein und arbeitet nach Plan.",
                 "[N] teilte sich die Arbeitszeit sinnvoll ein und arbeitete nach Plan."),
                ("[N] bereitet sich gewissenhaft auf Proben vor.",
                 "[N] bereitete sich gewissenhaft auf Proben vor.")
            ],
            "3": [
                ("[N] erledigt Hausaufgaben meist, jedoch nicht immer vollständig.",
                 "[N] erledigte Hausaufgaben meist, jedoch nicht immer vollständig."),
                ("[N] arbeitet mit klaren Arbeitsaufträgen selbstständig; bei offenen Aufgaben braucht [er] noch Unterstützung.",
                 "[N] arbeitete mit klaren Arbeitsaufträgen selbstständig; bei offenen Aufgaben brauchte [er] noch Unterstützung."),
                ("[N] führt [sein]e Hefte überwiegend ordentlich; Einträge fehlen gelegentlich.",
                 "[N] führte [sein]e Hefte überwiegend ordentlich; Einträge fehlten gelegentlich."),
                ("[N] bereitet sich auf Proben vor, beginnt damit aber oft zu spät; ein Lernplan kann [ihm] helfen.",
                 "[N] bereitete sich auf Proben vor, begann damit aber oft zu spät; ein Lernplan konnte [ihm] helfen.")
            ],
            "4": [
                ("[N] vergisst Arbeitsmaterial häufiger; eine Checkliste für die Schultasche wird empfohlen.",
                 "[N] vergaß Arbeitsmaterial häufiger; eine Checkliste für die Schultasche wurde empfohlen."),
                ("[N] fertigt Hausaufgaben unregelmäßig an; das Eintragen ins Hausaufgabenheft sollte [er] konsequenter nutzen.",
                 "[N] fertigte Hausaufgaben unregelmäßig an; das Eintragen ins Hausaufgabenheft sollte [er] konsequenter nutzen."),
                ("[N] braucht bei der Einteilung [sein]er Arbeitszeit noch Hilfe.",
                 "[N] brauchte bei der Einteilung [sein]er Arbeitszeit noch Hilfe."),
                ("[N] arbeitet im Wochenplan nur mit Unterstützung zielgerichtet.",
                 "[N] arbeitete im Wochenplan nur mit Unterstützung zielgerichtet.")
            ],
            "5a": [
                ("[N] hat bisher häufig weder Material noch Hausaufgaben dabei. Eine tägliche Kontrolle der Schultasche zu Hause wird empfohlen.",
                 "[N] hatte bisher häufig weder Material noch Hausaufgaben dabei. Eine tägliche Kontrolle der Schultasche zu Hause wurde empfohlen."),
                ("[N] führt Hefte und Mappen bisher lückenhaft und unübersichtlich. Das gemeinsame Ordnen in regelmäßigen Abständen wird empfohlen.",
                 "[N] führte Hefte und Mappen bisher lückenhaft und unübersichtlich. Das gemeinsame Ordnen in regelmäßigen Abständen wurde empfohlen."),
                ("[N] bereitet sich bisher kaum auf Leistungsnachweise vor. Regelmäßiges Wiederholen in kleinen Einheiten wird empfohlen.",
                 "[N] bereitete sich bisher kaum auf Leistungsnachweise vor. Regelmäßiges Wiederholen in kleinen Einheiten wurde empfohlen."),
                ("[N] nutzt das Tablet im Unterricht bisher häufig für unterrichtsfremde Dinge. Klare Regeln zur Nutzung werden empfohlen.",
                 "[N] nutzte das Tablet im Unterricht bisher häufig für unterrichtsfremde Dinge. Klare Regeln zur Nutzung wurden empfohlen.")
            ],
            "5b": [
                ("[N] erledigt Hausaufgaben bisher fast nie. Feste Lernzeiten zu Hause und eine tägliche Kontrolle durch die Erziehungsberechtigten sind notwendig.",
                 "[N] erledigte Hausaufgaben bisher fast nie. Feste Lernzeiten zu Hause und eine tägliche Kontrolle durch die Erziehungsberechtigten waren notwendig."),
                ("[N] kommt bisher meist ohne das nötige Arbeitsmaterial in den Unterricht. Eine enge Absprache zwischen Elternhaus und Schule ist notwendig.",
                 "[N] kam bisher meist ohne das nötige Arbeitsmaterial in den Unterricht. Eine enge Absprache zwischen Elternhaus und Schule war notwendig."),
                ("[D] gelingt es noch nicht, Aufgaben ohne ständige Anleitung zu beginnen. Ein individueller Tagesplan wird empfohlen.",
                 "[D] gelang es noch nicht, Aufgaben ohne ständige Anleitung zu beginnen. Ein individueller Tagesplan wurde empfohlen."),
                ("[N] hat Praktikumsunterlagen und Bewerbungsmappe bisher nicht vollständig angefertigt. Eine Begleitung durch Klassenleitung und Berufseinstiegsbegleitung wird empfohlen.",
                 "[N] hatte Praktikumsunterlagen und Bewerbungsmappe bisher nicht vollständig angefertigt. Eine Begleitung durch Klassenleitung und Berufseinstiegsbegleitung wurde empfohlen.")
            ]
        ],
        "lav.reflexion": [
            "1": [
                ("[N] erkennt [sein]e Fehler selbst, analysiert ihre Ursachen und verbessert sich gezielt.",
                 "[N] erkannte [sein]e Fehler selbst, analysierte ihre Ursachen und verbesserte sich gezielt."),
                ("[N] setzt sich eigene Lernziele und überprüft selbstständig, ob [er] sie erreicht hat.",
                 "[N] setzte sich eigene Lernziele und überprüfte selbstständig, ob [er] sie erreicht hatte."),
                ("[N] nutzt verschiedene Lernstrategien und wählt passend zur Aufgabe die geeignete aus.",
                 "[N] nutzte verschiedene Lernstrategien und wählte passend zur Aufgabe die geeignete aus."),
                ("[N] beschreibt [sein]en Lernweg im Lernentwicklungsgespräch differenziert und nachvollziehbar.",
                 "[N] beschrieb [sein]en Lernweg im Lernentwicklungsgespräch differenziert und nachvollziehbar.")
            ],
            "2": [
                ("[N] berichtigt Fehler sorgfältig und lernt daraus.",
                 "[N] berichtigte Fehler sorgfältig und lernte daraus."),
                ("[N] fragt nach, wenn [er] etwas nicht verstanden hat, und nutzt Hilfen gezielt.",
                 "[N] fragte nach, wenn [er] etwas nicht verstanden hatte, und nutzte Hilfen gezielt."),
                ("[N] schätzt [sein]e Leistungen im Lernentwicklungsgespräch realistisch ein.",
                 "[N] schätzte [sein]e Leistungen im Lernentwicklungsgespräch realistisch ein."),
                ("[N] wendet bekannte Lernstrategien wie Markieren oder Zusammenfassen selbstständig an.",
                 "[N] wendete bekannte Lernstrategien wie Markieren oder Zusammenfassen selbstständig an.")
            ],
            "3": [
                ("[N] berichtigt Fehler nach Aufforderung, erkennt ihre Ursachen aber noch nicht immer.",
                 "[N] berichtigte Fehler nach Aufforderung, erkannte ihre Ursachen aber noch nicht immer."),
                ("[N] kann [sein]e Stärken gut benennen; bei [sein]en Lernfeldern braucht [er] noch Hilfe.",
                 "[N] konnte [sein]e Stärken gut benennen; bei [sein]en Lernfeldern brauchte [er] noch Hilfe."),
                ("[N] schätzt [sein]e Leistungen meist etwas zu positiv ein.",
                 "[N] schätzte [sein]e Leistungen meist etwas zu positiv ein."),
                ("[N] traut sich manchmal zu wenig zu; [sein]e Leistungen sind oft besser, als [er] selbst denkt.",
                 "[N] traute sich manchmal zu wenig zu; [sein]e Leistungen waren oft besser, als [er] selbst dachte.")
            ],
            "4": [
                ("[N] braucht Unterstützung, um aus Fehlern die richtigen Schlüsse zu ziehen.",
                 "[N] brauchte Unterstützung, um aus Fehlern die richtigen Schlüsse zu ziehen."),
                ("[N] nutzt Rückmeldungen der Lehrkräfte noch selten für die eigene Verbesserung.",
                 "[N] nutzte Rückmeldungen der Lehrkräfte noch selten für die eigene Verbesserung."),
                ("[N] kennt einige Lernstrategien, wendet sie aber nur nach Aufforderung an.",
                 "[N] kannte einige Lernstrategien, wendete sie aber nur nach Aufforderung an."),
                ("[N] verliert [sein]e Ziele aus dem Lernentwicklungsgespräch schnell aus dem Blick; eine regelmäßige Erinnerung daran hilft [ihm].",
                 "[N] verlor [sein]e Ziele aus dem Lernentwicklungsgespräch schnell aus dem Blick; eine regelmäßige Erinnerung daran half [ihm].")
            ],
            "5a": [
                ("[N] berichtigt Fehler bisher selten. Regelmäßige Verbesserungen mit Kontrolle werden empfohlen.",
                 "[N] berichtigte Fehler bisher selten. Regelmäßige Verbesserungen mit Kontrolle wurden empfohlen."),
                ("[D] fällt es noch schwer, eigene Stärken und Schwächen zu erkennen. Ein Lerntagebuch kann [ihm] dabei helfen.",
                 "[D] fiel es noch schwer, eigene Stärken und Schwächen zu erkennen. Ein Lerntagebuch konnte [ihm] dabei helfen."),
                ("[N] fragt bei Verständnisschwierigkeiten bisher kaum nach. Es wird empfohlen, Fragen gezielt zu notieren und zu stellen.",
                 "[N] fragte bei Verständnisschwierigkeiten bisher kaum nach. Es wurde empfohlen, Fragen gezielt zu notieren und zu stellen."),
                ("[N] lässt sich von Misserfolgen bisher stark entmutigen. Ermutigende Rückmeldungen und kleine Lernziele werden empfohlen.",
                 "[N] ließ sich von Misserfolgen bisher stark entmutigen. Ermutigende Rückmeldungen und kleine Lernziele wurden empfohlen.")
            ],
            "5b": [
                ("[N] überprüft [sein]e Arbeit bisher nicht und nimmt Hinweise zu Fehlern kaum an. Regelmäßige Lerngespräche sind notwendig.",
                 "[N] überprüfte [sein]e Arbeit bisher nicht und nahm Hinweise zu Fehlern kaum an. Regelmäßige Lerngespräche waren notwendig."),
                ("[D] gelingt es noch nicht, [sein]en Lernstand einzuschätzen. Gemeinsam vereinbarte, überprüfbare Ziele werden empfohlen.",
                 "[D] gelang es noch nicht, [sein]en Lernstand einzuschätzen. Gemeinsam vereinbarte, überprüfbare Ziele wurden empfohlen."),
                ("[N] wiederholt bisher dieselben Fehler, ohne Hilfen zu nutzen. Eine Förderung in kleinen Schritten mit enger Begleitung wird empfohlen.",
                 "[N] wiederholte bisher dieselben Fehler, ohne Hilfen zu nutzen. Eine Förderung in kleinen Schritten mit enger Begleitung wurde empfohlen."),
                ("[N] schätzt [sein]e Chancen auf den Abschluss bisher unrealistisch ein. Ein Beratungsgespräch mit Klassenleitung und Erziehungsberechtigten wird dringend empfohlen.",
                 "[N] schätzte [sein]e Chancen auf den Abschluss bisher unrealistisch ein. Ein Beratungsgespräch mit Klassenleitung und Erziehungsberechtigten wurde dringend empfohlen.")
            ]
        ]
    ]

    /// Muster für „Zusätzliches Engagement“ (Bezeichnung, Präsens, Präteritum).
    static let engagement: [(String, String, String)] = [
        ("Klassensprecher/in", "[N] vertritt als [Klassensprecher] die Anliegen der Klasse zuverlässig und mit viel Einsatz.", "[N] vertrat als [Klassensprecher] die Anliegen der Klasse zuverlässig und mit viel Einsatz."),
        ("Schülerrat", "[N] bringt sich im Schülerrat engagiert für die Belange der Schülerinnen und Schüler ein.", "[N] brachte sich im Schülerrat engagiert für die Belange der Schülerinnen und Schüler ein."),
        ("Streitschlichtung", "[N] hilft in der Streitschlichtung Mitschülerinnen und Mitschülern verlässlich, Konflikte fair zu lösen.", "[N] half in der Streitschlichtung Mitschülerinnen und Mitschülern verlässlich, Konflikte fair zu lösen."),
        ("Pausenhelferdienst", "[N] sorgt im Pausenhelferdienst zuverlässig für ein gutes Miteinander auf dem Pausenhof.", "[N] sorgte im Pausenhelferdienst zuverlässig für ein gutes Miteinander auf dem Pausenhof."),
        ("Busbegleitung", "[N] übernimmt verantwortungsvoll die Busbegleitung und achtet auf die Sicherheit jüngerer Kinder.", "[N] übernahm verantwortungsvoll die Busbegleitung und achtete auf die Sicherheit jüngerer Kinder."),
        ("Tutorendienst 5. Klassen", "[N] steht den 5. Klassen im Tutorendienst als hilfsbereite Ansprechperson zur Seite.", "[N] stand den 5. Klassen im Tutorendienst als hilfsbereite Ansprechperson zur Seite."),
        ("Wettbewerb", "[N] vertritt die Schule mit großem Einsatz beim …", "[N] vertrat die Schule mit großem Einsatz beim …"),
        ("Stellv. Klassensprecher/in", "[N] setzt sich als [stellvertretender Klassensprecher] mit großem Einsatz für die Interessen der Klasse ein.", "[N] setzte sich als [stellvertretender Klassensprecher] mit großem Einsatz für die Interessen der Klasse ein."),
        ("Schülersprecher/in", "[N] vertritt als [Schülersprecher] die Anliegen der Schülerinnen und Schüler engagiert und verantwortungsvoll.", "[N] vertrat als [Schülersprecher] die Anliegen der Schülerinnen und Schüler engagiert und verantwortungsvoll."),
        ("Schulsanitätsdienst", "[N] übernimmt im Schulsanitätsdienst zuverlässig Verantwortung für andere.", "[N] übernahm im Schulsanitätsdienst zuverlässig Verantwortung für andere."),
        ("Medienscout", "[N] unterstützt als Medienscout Mitschülerinnen und Mitschüler beim sicheren Umgang mit digitalen Medien.", "[N] unterstützte als Medienscout Mitschülerinnen und Mitschüler beim sicheren Umgang mit digitalen Medien."),
        ("Tablet- und Technikdienst", "[N] hilft zuverlässig bei der Betreuung der Tablets und der Technik in der Klasse.", "[N] half zuverlässig bei der Betreuung der Tablets und der Technik in der Klasse."),
        ("Schülerzeitung", "[N] arbeitet engagiert an der Schülerzeitung mit.", "[N] arbeitete engagiert an der Schülerzeitung mit."),
        ("Schülerfirma / Pausenverkauf", "[N] übernimmt zuverlässig Aufgaben im Pausenverkauf der Schule.", "[N] übernahm zuverlässig Aufgaben im Pausenverkauf der Schule."),
        ("Schulbücherei", "[N] betreut zuverlässig die Schulbücherei.", "[N] betreute zuverlässig die Schulbücherei."),
        ("Lesepatenschaft", "[N] unterstützt im Rahmen einer Lesepatenschaft jüngere Schülerinnen und Schüler geduldig beim Lesen.", "[N] unterstützte im Rahmen einer Lesepatenschaft jüngere Schülerinnen und Schüler geduldig beim Lesen."),
        ("Umwelt- und Energiedienst", "[N] setzt sich im Umwelt- und Energiedienst engagiert für den Umweltschutz an der Schule ein.", "[N] setzte sich im Umwelt- und Energiedienst engagiert für den Umweltschutz an der Schule ein."),
        ("Schulgarten", "[N] kümmert sich zuverlässig und mit viel Einsatz um den Schulgarten.", "[N] kümmerte sich zuverlässig und mit viel Einsatz um den Schulgarten."),
        ("Schulveranstaltungen", "[N] hilft bereitwillig bei der Vorbereitung und Durchführung von Schulveranstaltungen.", "[N] half bereitwillig bei der Vorbereitung und Durchführung von Schulveranstaltungen."),
        ("Tag der offenen Tür", "[N] stellt die Schule beim Tag der offenen Tür engagiert und freundlich vor.", "[N] stellte die Schule beim Tag der offenen Tür engagiert und freundlich vor."),
        ("Schulmannschaft", "[N] vertritt die Schule erfolgreich in der Schulmannschaft …", "[N] vertrat die Schule erfolgreich in der Schulmannschaft …"),
        ("Zusätzliche Klassendienste", "[N] übernimmt über die üblichen Dienste hinaus freiwillig Aufgaben für die Klasse.", "[N] übernahm über die üblichen Dienste hinaus freiwillig Aufgaben für die Klasse."),
        ("Patenschaft für neue Mitschüler", "[N] begleitet neue Mitschülerinnen und Mitschüler hilfsbereit und erleichtert ihnen den Einstieg in die Klasse.", "[N] begleitete neue Mitschülerinnen und Mitschüler hilfsbereit und erleichterte ihnen den Einstieg in die Klasse.")
    ]
}
