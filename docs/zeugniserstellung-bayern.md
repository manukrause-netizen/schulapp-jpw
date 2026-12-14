# Zeugniserstellung Bayern – Grund- und Mittelschule (Jgst. 1–9)

> Fachliche Grundlage für das Modul **Noten → Zeugniserstellung / Qualimodus** der V2-App (v2/SchulAppV2/Zeugnis*.swift, QualiView.swift).
> Ergänzend gelten die schulinternen Zeugnisvorgaben der JPW (Zwischenzeugnis im Präsens, sonst Präteritum; Blocksatz mit Silbentrennung; nach jedem Absatz „-/-“; Name, „der Schüler/die Schülerin“ und Pronomen wechseln ab; Kategorien erscheinen nicht im Zeugnis).
> Die JPW ist eine reine Mittelschule (Jgst. 5–9); Grundschul-Teile stehen hier nur zur Vollständigkeit.

> **Zweck:** Arbeitsgrundlage für Claude (und Lehrkräfte) beim Entwerfen von Zeugnistexten, Lernentwicklungsgesprächen (LEG), Zwischen-, Jahres-, Abschluss-/Entlass- und Quali-Zeugnissen an bayerischen Grund- und Mittelschulen.
> **Vorlage für Aufbau und Felder:** edoop-Zeugnisprogramm (Bayern), wie es an der JPW Theres eingerichtet ist.
> **Rechtsstand:** geprüft am 14.12.2026 auf gesetze-bayern.de (GrSO, MSO und BayEUG in der ab 01.08./02.10.2026 geltenden Fassung, BaySchO, Zeugnismuster-Bekanntmachungen GS/MS mit Änderungen bis 2026).
> **Wichtig:** Rechtlich verbindlich sind nur die Originaltexte. Vor jeder Zeugnisrunde die Paragraphen kurz gegenprüfen, da GrSO/MSO fast jedes Jahr zum 01.08. geändert werden.

---

## 0. Arbeitsanweisung für Claude (Kurzfassung)

1. **Zuerst klären:** Schulart (GS/MS), Jahrgangsstufe, Klassenart (Regelklasse, M-Zug, Deutschklasse, Praxisklasse), Zeugnisart (LEG, Zwischen-, Jahres-, Abschluss-/Entlass-, Quali-Zeugnis), Besonderheiten (Notenschutz, i. L., DaZ, Gefährdung, Vorrücken auf Probe).
2. **Felder exakt nach dem amtlichen Muster bzw. der edoop-Vorlage** befüllen (Kap. 3). Keine eigenen Rubriken erfinden.
3. **Formulierungsregeln** (Kap. 4) einhalten: positiv, beobachtbar, entwicklungsorientiert, ohne Diagnosen, ohne Codes.
4. **Pflichtvermerke** (Kap. 5) wortgenau übernehmen.
5. **Datenschutz:** In Entwürfen Platzhalter verwenden (`[Vorname]`, `[er/sie]`, `[ihm/ihr]`), keine echten Schülerdaten in Chats oder Dateien außerhalb von edoop/ASV.
6. **Rechnen** (Vorrücken, Abschluss, Quali) immer nach Kap. 6 und mit Rechenweg ausgeben.
7. Lehrplanbezug: LehrplanPLUS Grundschule bzw. LehrplanPLUS Mittelschule (Regelklasse) – Kompetenzbereiche aus Kap. 3.5.

---

## 1. Rechtsgrundlagen (Überblick)

| Quelle | Inhalt für Zeugnisse |
|---|---|
| **BayEUG Art. 52** | Notenstufen 1–6 mit Definition; Zeugnisse in pädagogischer Verantwortung unter Gleichbehandlung; Bemerkungen über Anlagen, Mitarbeit und Verhalten (Abs. 3 S. 3); Nachteilsausgleich und Notenschutz (Abs. 5) |
| **BayEUG Art. 53** | Vorrücken und Wiederholen (Grundsatz) |
| **GrSO §§ 10–15** | Leistungsnachweise, Bewertung, Förderplan, Vorrücken, Schulbesuch, **§ 15 Zwischen- und Jahreszeugnisse inkl. LEG** |
| **GrSO § 6** | Zwischeninformation und Übertrittszeugnis Jgst. 4 |
| **MSO §§ 12–18** | Leistungsnachweise, Bewertung, Vorrücken, Vorrücken auf Probe, **§ 18 Zwischen- und Jahreszeugnisse inkl. LEG** |
| **MSO §§ 19–22** | Erfolgreicher Abschluss der Mittelschule (auch nachträglich, Praxis-/Deutschklasse) |
| **MSO §§ 23–28** | Qualifizierender Abschluss (besondere Leistungsfeststellung, Bewertung, Zeugnis, Wiederholung, andere Bewerber) |
| **BaySchO §§ 31–36** | Individuelle Unterstützung, Nachteilsausgleich, Notenschutz, **Zeugnisvermerk (§ 36 Abs. 7)** |
| **BaySchO §§ 37–41** | Schülerunterlagen, Zeugnisabschriften, Aufbewahrung, Einsicht |
| **Bek. Zeugnismuster GS** (BayMBl. 2020 Nr. 748, zuletzt geändert BayMBl. 2026 Nr. 271) | Amtliche Formulare GS + Hinweise Nr. 1.1–1.7 |
| **Bek. Zeugnismuster MS** (BayMBl. 2020 Nr. 747, zuletzt geändert BayMBl. 2026 Nr. 24) | Amtliche Formulare MS (Anlagen 1–31) + Hinweise Nr. 1.1–1.6 |

### 1.1 Notenstufen (Art. 52 Abs. 2 BayEUG)

| Note | Bezeichnung | Bedeutung |
|---|---|---|
| 1 | sehr gut | entspricht den Anforderungen in besonderem Maße |
| 2 | gut | entspricht voll den Anforderungen |
| 3 | befriedigend | entspricht im Allgemeinen den Anforderungen |
| 4 | ausreichend | weist Mängel auf, entspricht aber im Ganzen noch den Anforderungen |
| 5 | mangelhaft | entspricht nicht den Anforderungen; Grundkenntnisse trotz deutlicher Lücken vorhanden |
| 6 | ungenügend | entspricht nicht den Anforderungen; selbst Grundkenntnisse nicht erkennbar |

- **Keine Zwischennoten** (GrSO § 11 Abs. 1, MSO § 13 Abs. 1) – auch keine Tendenzen im Zeugnis.
- **Keine Gruppennoten** – immer die Einzelleistung bewerten.
- Die Zeugnisnote ist **kein reiner Rechenwert**: Bildung „auf Grund der Einzelnoten … in pädagogischer Verantwortung" (GrSO § 15 Abs. 5, MSO § 18 Abs. 6).
- **„i. L."** = individuelle Leistungsbewertung, wenn Noten durch allgemeine Bewertung ersetzt werden (Zeugnismuster Nr. 1.5).

### 1.2 Hinweise aus den Zeugnismuster-Bekanntmachungen (wörtlich sinngemäß übernommen)

**Für GS und MS gleich:**
- Zeugnisse nach den amtlichen Mustern im Format DIN A4; Abweichungen nur geringfügig aus drucktechnischen Gründen.
- **Nr. 1.1:** Das Zeugnis ist in der Länge variabel und kann bei Bedarf mehr als zwei Seiten umfassen. **Schriftart und Schriftgröße nicht verändern.** Kein Seitenumbruch innerhalb eines Textfeldes.
- **Nr. 1.2:** In den Textfeldern Aussagen zum Kompetenzerwerb nach Maßgabe der GrSO/MSO. Textfelder sind zunächst einzeilig und wachsen mit. **Umfang der Aussagen entscheidet die Lehrkraft in pädagogischer Verantwortung.** Nicht ausgefüllte optionale Felder bleiben frei. **Die Kennzeichnung „-/-" am Textende ist nicht erforderlich.**
- **Nr. 1.3:** Bei Religionslehre in Klammern das Bekenntnis angeben, z. B. „Religionslehre (rk)". Wer nicht teilnimmt: Ethik.
- **Nr. 1.4:** Bei Unterricht nach Lehrplan DaZ ersetzt „Deutsch als Zweitsprache" das Fach Deutsch (GS: nicht im Übertrittszeugnis).
- **Nr. 1.5:** „i. L." für individuelle Leistungsbewertung.

**Nur GS:**
- Optionales Feld „Zusätzliches Engagement" bleibt frei, wenn nicht ausgefüllt.
- **Vor dem Feld „Aussagen zum Kompetenzerwerb in den Fächern" erfolgt ein Seitenumbruch**; ansonsten ist der Seitenumbruch variabel.
- **Nr. 1.6:** Im Übertrittszeugnis bei Bedarf die Musiknote im Feld „Ggf. ergänzende Bemerkungen".
- **Nr. 1.7:** Flexible Grundschule: statt Jahrgangsstufe „Eingangsstufe – Schulbesuchsjahr".

**Nur MS:**
- M-Zug: Formular der Jahrgangsstufe mit Zusatzüberschrift „Mittlere-Reife-Zug".

---

## 2. Termine Schuljahr 2026/27 (berechnet nach GrSO/MSO und Ferienplan)

| Was | Regel | Datum 2026/27 |
|---|---|---|
| Zwischeninformation Jgst. 4 | letzter Unterrichtstag der 2. vollen Unterrichtswoche im Januar (GrSO § 6 Abs. 2) | **Fr 22.01.2027** |
| Zwischenzeugnisse / LEG-Zeitraum GS 1–3, MS 5–9 | letzter Unterrichtstag der 2. vollen Unterrichtswoche im Februar (GrSO § 15 Abs. 1, MSO § 18 Abs. 1); Frühjahrsferien 08.–12.02.2027 | **Fr 19.02.2027** |
| Übertrittszeugnis Jgst. 4 | erster Unterrichtstag im Mai (GrSO § 6 Abs. 3) | **Mo 03.05.2027** |
| Jahreszeugnisse | letzter Unterrichtstag des Schuljahres | **Fr 30.07.2027** |
| Abschlusszeugnisse Jgst. 9 | letzter Unterrichtstag, sofern nicht per Bekanntmachung ein anderer Tag für Abschlussklassen festgelegt ist (MSO § 18 Abs. 1) | KM-Bekanntmachung prüfen; Entlassfeier JPW: 23.07.2027 |
| Quali JPW Theres 2027 | schulinterne Planung | Projektprüfung 23.–30.04., Sport/Informatik/Reli 14.05., GPG/NT 11.06., Englisch 24.06., Deutsch 28.06., Mathe 30.06., Nachprüfungen 06./07.07.2027 |
| Zulassungsantrag externe Quali-Bewerber | bis einschließlich 1. März (MSO § 28 Abs. 2) | **01.03.2027** |
| Probezeit bei Vorrücken auf Probe (M-Zug) | bis 15. Dezember, ggf. +2 Monate (MSO § 16 Abs. 3) | 15.12. |

---

## 3. Zeugnisarten nach Schulart und Jahrgangsstufe

### 3.1 Übersicht

| Jgst. | Halbjahr | Schuljahresende | Grundlage |
|---|---|---|---|
| **1** | ZZ (Bericht) **oder dok. LEG** | JZ (Bericht) **oder dok. LEG** | GrSO § 15 Abs. 2, 7 |
| **2** | ZZ (Bericht) **oder dok. LEG** | **JZ mit Noten** (kein LEG möglich) | GrSO § 15 Abs. 2, 7 |
| **3** | ZZ mit Noten **oder dok. LEG** | JZ mit Noten **oder dok. LEG** | GrSO § 15 Abs. 2, 7 |
| **4** | **Zwischeninformation** (Jan.), **Übertrittszeugnis** (Mai) | JZ mit Noten (kein LEG möglich) | GrSO § 6, § 15 |
| **5–7** | ZZ **oder dok. LEG** | JZ (Jgst. 5: mit Eignungsfeststellung Gym/RS) | MSO § 18 Abs. 9, § 3 Abs. 1 |
| **8** | ZZ (Aushändigung auch im LEG möglich) | JZ | MSO § 18 Abs. 10 |
| **9** | ZZ (Aushändigung auch im LEG möglich) | **Abschlusszeugnis** bzw. **JZ mit Berufsschulpflicht-Vermerk**; ggf. **Quali-Zeugnis** zusätzlich | MSO §§ 18–26 |

ZZ = Zwischenzeugnis, JZ = Jahreszeugnis, dok. LEG = dokumentiertes Lernentwicklungsgespräch.

### 3.2 Grundschule (GrSO § 15, Zeugnismuster GS)

**Wer stellt fest?** Klassenleitung im Einvernehmen mit den Lehrkräften der Klasse; Fachbewertung aus den Einzelnoten in pädagogischer Verantwortung. Ohne hinreichende Leistungsnachweise: **Bemerkung statt Note** (§ 15 Abs. 5).

**ZZ Jgst. 1 und 2, JZ Jgst. 1 (Anlagen 1, 2) – Berichtszeugnis**
Bericht mit Beobachtungen zu Sozialverhalten, Lern- und Arbeitsverhalten, Leistungsstand in den Fächern und individueller Lernentwicklung. Formularfelder:
- **Sozialverhalten:** Soziale Verantwortung · Kooperation · Kommunikation · Konfliktverhalten
- **Lern- und Arbeitsverhalten:** Interesse und Motivation · Konzentration und Ausdauer · Lernorganisation und Lernreflexion
- **Fächer (Textfelder):** Religionslehre (…)/Ethik · Deutsch · Mathematik · Heimat- und Sachunterricht · Werken und Gestalten · Kunst – Musik – Sport
- **Individuelle Lernentwicklung: Fortschritte, Empfehlungen, Bemerkungen**
- **Zusätzliches Engagement** (optional)
- Schulort, Datum, Schulleitung, Klassenleitung, „Kenntnis genommen" (Erziehungsberechtigte)

**JZ Jgst. 2, ZZ und JZ Jgst. 3 (Anlagen 3–5) – Notenzeugnis mit Texten**
- Sozialverhalten und Lern- und Arbeitsverhalten wie oben
- **Noten in allen Pflichtfächern:** Religionslehre/Ethik, Deutsch, Mathematik, HSU, Werken und Gestalten, Kunst, Musik, Sport; Jgst. 3: Englisch-Zeile **ohne Note**
- **Zusätzliches Engagement** (optional)
- **Aussagen zum Kompetenzerwerb in den Fächern** (Seitenumbruch davor!)
- **Individuelle Lernentwicklung: Fortschritte, Empfehlungen, Bemerkungen**
- JZ: „[Vorname Nachname] rückt in die nächste Jahrgangsstufe vor." (Jgst. 3)

**Jgst. 4**
- **Zwischeninformation** (Jan.): Jahresfortgangsnoten aller Fächer, ggf. Gefährdungshinweis. Gestaltung frei nach Schulkonzept (edoop: frei gestaltbar).
- **Übertrittszeugnis** (Anlage 6): Noten D, M, HSU, Gesamtdurchschnitt, zusammenfassende Beurteilung „ist geeignet für den Besuch …" (Gymnasium ≤ 2,33; Realschule ≤ 2,66; sonst Mittelschule); Musiknote auf Antrag (musisches Gymnasium) unter „Ggf. ergänzende Bemerkungen". Kein Sozial-/Lernverhalten. Ordnungsmaßnahmen nur aus besonderem Anlass. Gilt nur für das folgende Schuljahr.
- **JZ Jgst. 4** (seit 01.07.2026 eigene Anlage 7): Noten, Bemerkungen; Englisch: **keine Note, ggf. Teilnahme bestätigen**. Aussagen zum Kompetenzerwerb sieht § 15 Abs. 2 nur für Jgst. 2 und 3 vor.

**Allgemein GS**
- Teilnahme an Arbeitsgemeinschaften, Förderunterricht und freiwilligen Tätigkeiten für die Schulgemeinschaft **würdigen**; Ordnungsmaßnahmen **nur aus besonderem Anlass**.
- DaZ: Note in DaZ; auf Antrag Note in Deutsch, wenn Deutschunterricht teilweise besucht (§ 15 Abs. 3).
- Sonderpädagogischer Förderbedarf: Noten durch allgemeine Bewertung ersetzen („i. L."), einzelne Fachnoten möglich; MSD beteiligen (§ 15 Abs. 4).
- Schulwechsel im Schuljahr: **Zwischenzeugnis** (§ 15 Abs. 1 S. 3).

### 3.3 Mittelschule (MSO § 18, Zeugnismuster MS)

**Inhalt aller ZZ/JZ (§ 18 Abs. 2):**
- Noten in **Pflicht- und Wahlpflichtfächern**, Bemerkungen nach Art. 52 Abs. 3 S. 3 BayEUG (Sozialverhalten, Lern- und Arbeitsverhalten)
- **Jgst. 5–7:** Aussagen zur Lernentwicklung in allen Fächern **möglich** (Entscheidung Lehrerkonferenz im Einvernehmen mit dem Schulforum vor Schuljahresbeginn)
- **Wahlunterricht:** Bemerkung zum erzielten Fortschritt; ohne ausreichenden Erfolg nicht erwähnen; Note nur auf Antrag
- **Arbeitsgemeinschaften** vermerken
- **JZ und Abschlusszeugnisse:** SMV-Tätigkeit und freiwillige Tätigkeiten für die Schulgemeinschaft **sollen** vermerkt werden
- **Ordnungsmaßnahmen:** in Abschlusszeugnissen und JZ mit Berufsschulpflicht-Vermerk **nie**, in anderen JZ nur aus besonderem Anlass
- **Jgst. 8 und 9: keine Formulierung, die den Übertritt ins Berufsleben erschwert** (§ 18 Abs. 2 S. 5)
- **Jgst. 9 Regelklasse:** JZ enthält die **Gesamtnote der Projektprüfung** (§ 18 Abs. 2 S. 4)
- Englisch: Sonderregel bei Übertritt vom Gymnasium mit anderer 1. Fremdsprache, bei Eintritt ohne Englischvorkenntnisse und aus Förderzentren (§ 18 Abs. 4); bei Förderunterricht Englisch: Bemerkung statt Note (§ 18 Abs. 6 S. 3)
- Keine hinreichenden Leistungsnachweise: **Bemerkung statt Note** (§ 18 Abs. 6 S. 2)

**Wer stellt fest?** Zeugnisnoten, Aussagen zur Lernentwicklung und die Bewertung von Sozial- sowie Lern- und Arbeitsverhalten: Klassenleitung im Einvernehmen mit den Lehrkräften der Klasse (§ 18 Abs. 6).

**Deutschklassen:** kein Zwischenzeugnis (§ 18 Abs. 1 S. 3).

**Verlassen im Schuljahr (Klassen-/Schulwechsel, Entlassung):** auf Antrag in Textform eine **Bescheinigung** über Dauer des Schulbesuchs und bisherige Leistungen (§ 18 Abs. 1 S. 4) – kein automatisches Zwischenzeugnis.

**Jgst. 5:** Im JZ wird die Eignung für Gymnasium bzw. Realschule festgestellt (§ 3 Abs. 1).

### 3.4 Aufbau in edoop (Vorlage JPW-Mittelschule, Zwischenzeugnis Jgst. 9)

Reihenfolge der Eingabefelder, wie sie in edoop eingerichtet sind:

1. **Sozialverhalten** – Soziale Verantwortung · Kooperation · Kommunikation · Konfliktverhalten
2. **Lern- und Arbeitsverhalten** – Interesse und Motivation · Konzentration und Ausdauer · Lernorganisation · Lernreflexion
3. **Fächer** jeweils mit Note (Ø aus der Notenverwaltung wird angezeigt) und Textfeld:
   - **Deutsch:** Sprechen und Zuhören · Lesen – mit Texten und weiteren Medien umgehen · Schreiben · Sprachgebrauch
   - **Mathematik:** Zahlen und Operationen · Sachaufgaben · Größen und Messen · Raum und Form · Funktionaler Zusammenhang · Daten und Zufall
   - **Englisch:** Wortschatz und dessen Anwendung in Sprache und Schrift · Aussprache und Intonation · Grammatik · Hörverstehen · Schreiben
   - **Religionslehre/Ethik, WiB, NT, GPG, Kunst, Sport, Informatik:** jeweils Feld „Bemerkungen"
   - **Wahlpflicht** (z. B. Ernährung und Soziales / Technik / Wirtschaft und Kommunikation): Note + „Bemerkungen"
4. **Zusätzliches Engagement**
5. **Gefährdung**
6. **Entlassung**
7. Schulort und Datum (vorbelegt: „Theres, den 19.02.2027")

**edoop-Bausteine:** Je Teilbereich gestuft **1, 2, 3, 4, 5a, 5b**; im Text steht „?" als Platzhalter für den Namen. Beispiel aus dem Katalog („Soziale Verantwortung"):
- 1 – „? hält sich in vorbildhafter Weise stets an vereinbarte Regeln"
- 2 – „? hält sich stets an vereinbarte Regeln"
- 3 – „? hält sich an vereinbarte Regeln"
- 4 – „? hält sich teilweise an vereinbarte Regeln"
- 5a – „? hält sich kaum an vereinbarte Regeln"
- 5b – „? hält sich nicht an vereinbarte Regeln"

Eigene Bausteine können angelegt und schulweit geteilt werden; „Zeilenumbruch" als eigener Baustein.

**edoop-Ablauf einer Zeugnisrunde:**
1. Layout nach amtlichem Muster (von edoop gepflegt)
2. Fachlehrkräfte tragen Noten und Texte ihrer Fächer selbst ein
3. Noten werden aus der Notenverwaltung übernommen; edoop prüft Vorrücken/Notenausgleich (Hinweis, Entscheidung bleibt bei der Schule)
4. Klassenleitung kontrolliert den Bearbeitungsstand je Fach, erinnert Kolleginnen und Kollegen
5. Freigabe an die Verwaltung → digitales Korrekturlesen mit Kommentaren
6. „Eingabe sperren" (einfrieren) → PDF herunterladen und drucken

> Hinweis JPW: Noten werden seit Nov. 2026 nur im Schulmanager Online geführt. Die automatische Notenübernahme in edoop greift dann nicht – Zeugnisnoten werden aus dem Schulmanager übertragen und gegengeprüft.
> (V2-App: Noten kommen aus der Notenverwaltung der App, das Zeugnis-PDF erstellt die App selbst.)

### 3.5 Kompetenzbereiche für Fachtexte (LehrplanPLUS)

| Fach | Grundschule | Mittelschule |
|---|---|---|
| Deutsch | Sprechen und Zuhören · Schreiben · Lesen – mit Texten und weiteren Medien umgehen · Sprachgebrauch untersuchen und reflektieren | Sprechen und Zuhören · Lesen – mit Texten und weiteren Medien umgehen · Schreiben · Sprachgebrauch |
| Mathematik | Zahlen und Operationen · Raum und Form · Größen und Messen · Daten und Zufall | Zahlen und Operationen · Sachaufgaben · Größen und Messen · Raum und Form · Funktionaler Zusammenhang · Daten und Zufall |
| Englisch | keine Note; Teilnahme (Jgst. 4) | Wortschatz … · Aussprache und Intonation · Grammatik · Hörverstehen · Schreiben (+ Leseverstehen, Sprechen, Sprachmittlung nach Bedarf) |

---

## 4. Lernentwicklungsgespräche (LEG)

### 4.1 Rechtsrahmen

| | Grundschule (GrSO § 15 Abs. 7) | Mittelschule (MSO § 18 Abs. 9, 10) |
|---|---|---|
| Ersetzt | ZZ in Jgst. 1–3; **JZ in Jgst. 1 und 3** | **nur ZZ** in Jgst. 5–7 |
| Jgst. 8/9 | – | ZZ kann **im Rahmen eines LEG ausgehändigt** werden (zeitnah zum ZZ-Termin). Dokumentiertes LEG **statt** ZZ nur, wenn wegen sonderpäd. Förderbedarf oder unzureichender Deutschkenntnisse keine Noten erteilt würden |
| Teilnehmende | Klassenleitung, Kind, Erziehungsberechtigte | Klassenleitung, Schüler/in, **mind. ein** Erziehungsberechtigter, weitere Personen nach Bedarf |
| Entscheidung | Lehrerkonferenz **im Einvernehmen mit dem Elternbeirat**, vor Schuljahresbeginn | Lehrerkonferenz **im Einvernehmen mit dem Schulforum**, vor Schuljahresbeginn |
| Ausnahme | Eltern wollen kein LEG → ZZ bzw. JZ | Eltern wollen kein LEG **oder** ZZ wird für Wechsel in den M-Zug bzw. an eine andere Schule gebraucht → ZZ |
| Vorrücken/Gefährdung | § 15 Abs. 6 gilt entsprechend (Gefährdung dokumentieren) | Gefährdung im Protokoll festhalten (edoop-Feld „Gefährdung") |

### 4.2 Aufbau des Protokolls (edoop-Standardvorlage MS Jgst. 5–7, 1. Halbjahr; ISB-Dokumentationsbogen GS)

1. **Kopf:** Schule, Schuljahr, Jgst./Klasse, Name, Datum, Teilnehmende (normaler Kopfbereich oder Deckblatt)
2. **Erklärung** (Einleitungstext zum Gespräch)
3. **Zusätzliches Engagement**
4. **Legende** der Bewertungsstufen: **fast immer · oft · teilweise · zu wenig**
5. **Sozialverhalten** (Teilkompetenzen wie im Zeugnis)
6. **Lern- und Arbeitsverhalten**
7. **Fächer** mit Kompetenzen; Noten je nach Fach als **Pflicht** (z. B. M, E, Inf, WiB, NT, GPG, Sport, Technik, WiK, ES) oder **optional** (z. B. Rel/Ethik, Deutsch, DaZ, Musik, Kunst, IdG) – laut edoop-Vorlage
8. **Gefährdung** (falls zutreffend)
9. **Zielvereinbarung** (Feldgröße klein/mittel/groß; wächst mit)
10. **Unterschriften:** Schüler/in, Erziehungsberechtigte, Klassenleitung, optional Schulleitung

### 4.3 Gesprächsführung und Zielvereinbarung

- **Ablauf (ca. 20–30 Min.):** Begrüßung → Selbsteinschätzung des Kindes/Jugendlichen (vorab mit Bogen vorbereitet) → Rückmeldung Lehrkraft (Stärken zuerst) → Sicht der Eltern → gemeinsame Ziele → Unterschriften.
- **1 bis höchstens 3 Ziele** vereinbaren (ISB-Empfehlung GS; für MS übernehmen).
- Ziele **SMART** und in **Ich-Form** des Kindes: *Mein Ziel* – *So erreiche ich es* – *Dabei hilft mir* (Lehrkraft/Eltern) – *Überprüfung bis*.
- Anrede: **GS und MS 5–7 in Du-Form** an das Kind möglich (edoop: Du- oder Er/Sie-Form je Jahrgangsstufe einstellbar); Protokoll einheitlich halten.
- Selbsteinschätzung des Kindes kann in edoop integriert werden.

**Beispiele Zielvereinbarung**
- „Ich melde mich in jeder Deutschstunde mindestens zweimal. Frau/Herr [Name] gibt mir ein Zeichen, wenn es gut geklappt hat. Wir schauen nach den Osterferien, wie es läuft."
- „Ich übe dreimal pro Woche 10 Minuten das Einmaleins mit der Lern-App. Meine Eltern erinnern mich daran."
- „Ich schreibe meine Hausaufgaben jeden Tag vollständig in mein Hausaufgabenheft und lasse es freitags von meiner Klassenleitung abzeichnen."

---

## 5. Formulierungsrichtlinien für Zeugnistexte

### 5.1 Grundsätze

1. **Rechtsgrundlage:** Bemerkungen über *Anlagen, Mitarbeit und Verhalten* (Art. 52 Abs. 3 S. 3 BayEUG); kompetenzorientiert nach LehrplanPLUS.
2. **Beobachtbar und konkret** statt Charakterurteil: „bringt eigene Ideen in Gruppenarbeiten ein" statt „ist ein kreativer Mensch".
3. **Stärken zuerst**, dann Entwicklungsfelder als **Empfehlung** („Es wird empfohlen …", „Weitere Fortschritte erzielt [Vorname], wenn …").
4. **Ehrlich und stimmig zur Note** – Text und Note dürfen sich nicht widersprechen.
5. **Keine Zeugnis-Geheimcodes** und keine doppeldeutigen Formulierungen („bemühte sich", „im Rahmen seiner Möglichkeiten" nur mit Bedacht).
6. **Keine Diagnosen, Krankheiten, Förderbedarfe, familiären Umstände, Herkunft, Religion** im Text. Bei Notenschutz nur die nicht bewertete Leistung nennen (BaySchO § 36 Abs. 7).
7. **Nachteilsausgleich wird nie im Zeugnis erwähnt** (BaySchO § 36 Abs. 7 S. 1).
8. **Jgst. 8/9:** nichts, was den Berufseinstieg erschwert (z. B. keine Fehlzeiten-, Unpünktlichkeits- oder Verhaltensvorwürfe in verletzender Schärfe; Entwicklungsbedarf neutral formulieren).
9. **Ordnungsmaßnahmen** nur aus besonderem Anlass (in Abschlusszeugnissen nie).
10. **Fehltage** werden in bayerischen GS/MS-Zeugnissen nicht ausgewiesen.
11. **Sprache:** 3. Person, Vorname; Präsens; ganze Sätze; geschlechtergerechte, aber einfache Sprache; GS-Texte für Eltern verständlich, ohne Fachjargon. (JPW: Zwischenzeugnis Präsens, alle anderen Zeugnisse Präteritum.)
12. **Umfang:** Pro Teilbereich 1–2 Sätze; Fachtexte GS 2–4 Sätze, MS 1–3 Sätze. Lieber präzise als lang.
13. **Datenschutz:** Entwürfe mit Platzhaltern, Endfassung nur in edoop. (V2-App: Endfassung als PDF aus der App, Daten verschlüsselt in der Sync-Datei.)

### 5.2 Stufenmodell für Textbausteine (an edoop 1–5b angelehnt)

| Stufe | Signalwörter |
|---|---|
| 1 | stets, in vorbildlicher Weise, ausgesprochen, sehr sicher, selbstständig auch bei anspruchsvollen Aufgaben |
| 2 | stets/zuverlässig, sicher, gewissenhaft |
| 3 | meist, im Allgemeinen, überwiegend sicher |
| 4 | teilweise, mit Unterstützung, noch nicht immer |
| 5a | kaum, nur mit intensiver Unterstützung |
| 5b | (noch) nicht – nur verwenden, wenn zutreffend; immer mit Empfehlung verbinden |

### 5.3 Musterbausteine Sozialverhalten (`[V]` = Vorname, `[er/sie]`)

**Soziale Verantwortung**
1. [V] hält sich in vorbildlicher Weise an vereinbarte Regeln und übernimmt selbstständig Verantwortung für die Klassengemeinschaft.
2. [V] hält sich zuverlässig an vereinbarte Regeln und geht achtsam mit Mitschülerinnen, Mitschülern und Material um.
3. [V] hält sich meist an vereinbarte Regeln und ist hilfsbereit, wenn [er/sie] darum gebeten wird.
4. [V] hält sich teilweise an vereinbarte Regeln; Erinnerungen helfen [ihm/ihr], diese einzuhalten.
5a. [V] fällt es noch schwer, sich an vereinbarte Regeln zu halten. Es wird empfohlen, die Klassenregeln gemeinsam zu wiederholen.

**Kooperation**
1. [V] arbeitet mit allen Mitschülerinnen und Mitschülern zielgerichtet zusammen und bringt die Gruppe durch eigene Ideen voran.
2. [V] arbeitet in Partner- und Gruppenarbeiten verlässlich mit und übernimmt Aufgaben im Team.
3. [V] arbeitet in Gruppen meist konstruktiv mit.
4. [V] beteiligt sich an Gruppenarbeiten, wenn die Aufgaben klar verteilt sind.
5a. [V] gelingt die Zusammenarbeit in der Gruppe bisher selten; feste Rollen in der Gruppe können [ihm/ihr] helfen.

**Kommunikation**
1. [V] hört anderen aufmerksam zu, äußert [seine/ihre] Meinung sachlich und begründet sie überzeugend.
2. [V] hält Gesprächsregeln ein und bringt sich mit passenden Beiträgen ein.
3. [V] hält Gesprächsregeln meist ein.
4. [V] hält Gesprächsregeln teilweise ein; es fällt [ihm/ihr] noch schwer, andere ausreden zu lassen.
5a. [V] braucht noch häufig Erinnerungen an die Gesprächsregeln.

**Konfliktverhalten**
1. [V] löst Konflikte selbstständig und fair und vermittelt auch zwischen anderen.
2. [V] trägt Meinungsverschiedenheiten sachlich aus und sucht nach gemeinsamen Lösungen.
3. [V] löst Konflikte meist friedlich; bei Bedarf nimmt [er/sie] Hilfe an.
4. [V] gelingt es mit Unterstützung, Konflikte friedlich zu lösen.
5a. [V] braucht bei Konflikten noch häufig die Hilfe Erwachsener; ein ruhiges Gespräch nach dem Streit hilft [ihm/ihr].

### 5.4 Musterbausteine Lern- und Arbeitsverhalten

**Interesse und Motivation**
1. [V] zeigt großes Interesse am Unterricht, stellt weiterführende Fragen und bringt sich mit eigenen Ideen ein.
2. [V] arbeitet interessiert und aktiv im Unterricht mit.
3. [V] beteiligt sich meist interessiert am Unterricht.
4. [V] beteiligt sich vor allem bei Themen, die [ihn/sie] ansprechen.
5a. [V] lässt sich bisher nur selten zur Mitarbeit motivieren.

**Konzentration und Ausdauer**
1. [V] arbeitet ausdauernd und hochkonzentriert, auch über längere Phasen.
2. [V] arbeitet konzentriert und bleibt bei Aufgaben dran.
3. [V] arbeitet meist konzentriert; bei längeren Aufgaben lässt die Ausdauer nach.
4. [V] lässt sich leicht ablenken; kurze Arbeitsphasen helfen [ihm/ihr].
5a. [V] fällt es noch schwer, sich auf Aufgaben zu konzentrieren.

**Lernorganisation** (MS getrennt, GS „Lernorganisation und Lernreflexion")
1. [V] plant [seine/ihre] Arbeit selbstständig, führt Hefte vorbildlich und hat Material stets vollständig dabei.
2. [V] arbeitet sorgfältig und erledigt Hausaufgaben zuverlässig.
3. [V] erledigt Aufgaben meist vollständig und ordentlich.
4. [V] braucht Unterstützung beim Ordnen von Material und beim vollständigen Erledigen der Hausaufgaben.
5a. [V] hat Material und Hausaufgaben selten vollständig; ein täglicher Blick ins Hausaufgabenheft wird empfohlen.

**Lernreflexion**
1. [V] schätzt [seine/ihre] Leistungen realistisch ein und leitet selbstständig nächste Lernschritte ab.
2. [V] kann [seine/ihre] Stärken und Schwächen benennen.
3. [V] schätzt [seine/ihre] Leistungen meist zutreffend ein.
4. [V] gelingt die Einschätzung der eigenen Leistung mit Unterstützung.
5a. [V] fällt es noch schwer, das eigene Lernen einzuschätzen.

### 5.5 Fachtexte – Satzbaukasten

- **Kompetenz + Ausprägung + Beleg:** „Beim Schreiben von Berichten hält [V] die W-Fragen sicher ein und formuliert sachlich."
- **Fortschritt:** „Im Bereich Größen und Messen hat [V] deutliche Fortschritte gemacht: Umrechnungen gelingen [ihm/ihr] inzwischen meist sicher."
- **Empfehlung:** „Regelmäßiges lautes Lesen zu Hause unterstützt [V] dabei, flüssiger zu lesen."
- **MS-Bemerkungsfelder (Fächer ohne Kompetenzraster):** 1 Satz zu Mitarbeit/Kompetenz, z. B. „In Natur und Technik führt [V] Versuche sorgfältig durch und protokolliert sie vollständig."

### 5.6 Individuelle Lernentwicklung (GS) – Muster

„[V] hat sich in diesem Halbjahr gut in der Klasse eingelebt. Besonders beim Lesen hat [er/sie] große Fortschritte gemacht und liest inzwischen kurze Texte sinnentnehmend. Im Rechnen über den Zehner wird [ihm/ihr] das Üben mit Material weiter helfen. Wir empfehlen, täglich einige Minuten gemeinsam zu lesen."

### 5.7 Zusätzliches Engagement – Muster

- „[V] engagierte sich als Klassensprecher/in / im Schülerrat."
- „[V] übernahm zuverlässig den Dienst als Pausenhelfer/in / Streitschlichter/in / Busbegleiter/in / Tutor/in für die 5. Klassen."
- „[V] nahm erfolgreich an der Arbeitsgemeinschaft [Name] teil."
- „[V] vertrat die Schule beim [Wettbewerb/Sportturnier]."

---

## 6. Pflichtvermerke und Bemerkungen (wortgenau)

| Situation | Vermerk / Formulierung | Grundlage |
|---|---|---|
| Vorrücken GS 3/4, MS 5–8 (Regel), M-Zug 7–9 | „[Vorname Nachname] rückt in die nächste Jahrgangsstufe vor." bzw. Nichtvorrücken vermerken | GrSO § 15 Abs. 6, MSO § 18 Abs. 7 |
| Nichtvorrücken GS 1/2 | Vermerk **nur** bei Nichtvorrücken, **schriftlich begründen** | GrSO § 15 Abs. 6 S. 2 |
| Gefährdung im 1. Halbjahr (GS 1–3, MS 5–8, M-Zug 7–8) | Gefährdung des Vorrückens im ZZ angeben, z. B. „Das Vorrücken in die nächste Jahrgangsstufe ist gefährdet." | GrSO § 15 Abs. 6 S. 3, MSO § 18 Abs. 7 S. 2 |
| Gefährdung **Jgst. 9 (und 10)** | **gesondertes Schreiben** an die Erziehungsberechtigten, dass der erfolgreiche Abschluss gefährdet ist (nicht nur im ZZ) | MSO § 18 Abs. 7 S. 2 Hs. 2 |
| Vorrücken auf Probe (M-Zug) | „Die Schülerin bzw. der Schüler erhält die vorläufige Erlaubnis zum Besuch der Jahrgangsstufe …" | MSO § 16 Abs. 2 |
| Kein erfolgreicher Abschluss nach Ende der Vollzeitschulpflicht | „Sie/Er ist zum Besuch der Berufsschule oder einer sie ersetzenden schulischen Einrichtung verpflichtet, sofern nicht freiwillig die Mittelschule besucht wird." | MSO § 18 Abs. 8 |
| Erfolgreicher Abschluss im JZ Jgst. 9 **M-Zug** | „Dieses Zeugnis schließt die Berechtigungen des erfolgreichen Abschlusses der Mittelschule ein." | MSO § 19 Abs. 1 S. 3 |
| Notenschutz (auch nur teilweise im Zeugniszeitraum) | Nicht bewertete Leistung benennen, **ohne** Beeinträchtigung zu nennen, z. B. „Auf die Bewertung der Rechtschreibleistung wurde verzichtet." / „Auf die Bewertung des Vorlesens wurde verzichtet." | Art. 52 Abs. 5 BayEUG, BaySchO § 34, § 36 Abs. 7 |
| Wahlunterricht | Bemerkung zum Fortschritt, z. B. „[V] nahm mit gutem Erfolg am Wahlunterricht [Fach] teil."; ohne Erfolg: nicht erwähnen | MSO § 18 Abs. 2 S. 6 |
| Keine hinreichenden Leistungsnachweise | Bemerkung statt Note, z. B. „[Fach]: Wegen fehlender Leistungsnachweise kann keine Note erteilt werden." | GrSO § 15 Abs. 5, MSO § 18 Abs. 6 |
| Quali nicht bestanden, Gesamtnote übernommen | „Im Fach/In den Fächern … hat sie/er sich einer besonderen Leistungsfeststellung unterzogen." | MSO § 26 Abs. 2 S. 1 |
| Projektprüfung (M-Zug/Deutschklasse Jgst. 9) | „Die Schülerin/Der Schüler hat sich einer Projektprüfung unterzogen und folgende Note erzielt: ___" – **Pflicht**, wenn dadurch der erfolgreiche Abschluss erreicht wird | MSO § 26 Abs. 2 S. 3–5 |
| Englisch GS Jgst. 4 | Teilnahme bestätigen, keine Note | GrSO § 15 Abs. 2 S. 3 |
| Religionslehre | Bekenntnis in Klammern | Zeugnismuster Nr. 1.3 |

---

## 7. Berechnungen

### 7.1 Vorrücken Grundschule Jgst. 3/4 (GrSO § 13 Abs. 3)
Nichtvorrücken **in der Regel**, wenn
- in **Deutsch oder Mathematik Note 6** und im anderen dieser Fächer **oder** in HSU keine bessere Note als 5, **oder**
- **Deutsch und Mathematik Note 5 und HSU Note 6**.
DaZ-Schüler: DaZ statt Deutsch. Entscheidung: Klassenleitung im Einvernehmen mit den Lehrkräften.

### 7.2 Vorrücken Mittelschule Regelklasse Jgst. 5–8 (MSO § 15 Abs. 2)
Nichtvorrücken **in der Regel**, wenn
- **Gesamtdurchschnitt aller Vorrückungsfächer schlechter als 4,00** **oder**
- **mehr als drei Fächer schlechter als 4**; **Note 6 zählt wie zweimal Note 5**.
**Vorrückungsfächer:** alle Pflicht- und Wahlpflichtfächer **außer Sport**.

### 7.3 Vorrücken M-Zug Jgst. 7–9 (MSO § 15 Abs. 4)
Nichtvorrücken, wenn **eine 6** oder **mehr als eine Note schlechter als 4** – sofern kein **Notenausgleich**:
- möglich bei höchstens zwei 5ern **oder** einer 6, wenn in Vorrückungsfächern **eine 1 oder zwei 2 oder drei 3**;
- ausgeschlossen bei ungenügender Mitarbeit oder **Note 6 in Deutsch**;
- Entscheidung Notenausgleich: Lehrerkonferenz.

### 7.4 Erfolgreicher Abschluss der Mittelschule, Jgst. 9 (MSO § 19)
Erreicht, wenn **Gesamtdurchschnitt aller Vorrückungsfächer mindestens 4,00** und **höchstens drei Fächer schlechter als 4** (6 zählt doppelt).
In Regelklassen zählt die **Projektprüfung als zusätzliches Vorrückungsfach**, **sofern dadurch** der Abschluss erreicht wird.

**Rechenbeispiel (Regelklasse):** Rel 3, D 5, M 5, E 4, Inf 3, WiB 4, NT 5, GPG 4, Kunst 3, WPF 4 → Summe 40, Ø 4,00, drei Fächer schlechter als 4 → **erreicht**.

### 7.5 Qualifizierender Abschluss (MSO §§ 23–26)

**Prüfungsfächer (Regelklasse):**
- Deutsch und Mathematik (alle)
- **eines** von: Englisch · Natur und Technik · GPG
- **eines** von: Religionslehre · Ethik · Islamischer Unterricht · Sport · Musik · Kunst · Informatik · Informatik und digitales Gestalten · Buchführung (nur ein benotet besuchtes Fach)
- Projektprüfung (WiB + berufsorientierendes Wahlpflichtfach) – bereits im Schuljahr abgelegt

**Arbeitszeiten:** D 195 · M 120 · E 120 schriftl. + 15 mündl. · NT/GPG je 75 · Rel/Eth/IU je 60 · Sport 30 (schriftl./mündl. Teil) · Musik 30 · Kunst 150 prakt. + 30 · Inf/IdG je 150 · Buchführung 60 Min.; Zusatz-Mündliche D/M je 10 Min.

**Gesamtbewertung (Teiler 18, § 25 Abs. 6):**

| Bestandteil | Gewicht |
|---|---|
| Deutsch: JFN ×2 + Prüfung ×2 | 4 |
| Mathematik: JFN ×2 + Prüfung ×2 | 4 |
| NT **oder** GPG: JFN ×2 + Prüfung ×2 – **oder** Englisch: JFN ×2 + schriftl. ×1 + mündl. ×1 | 4 |
| 3. Prüfungsfach (Rel, Sport, Inf …): JFN ×1 + Prüfung ×1 | 2 |
| Projektprüfung (Gesamtnote) | 2 |
| JFN Wirtschaft und Beruf | 1 |
| JFN berufsorientierendes Wahlpflichtfach | 1 |
| **Summe** | **18** |

**Bestanden:** Gesamtbewertung **mindestens 3,0**; **die zweite Stelle nach dem Komma bleibt unberücksichtigt** (3,08 → 3,0 → bestanden; 3,12 → 3,1 → nicht bestanden).
**Zusätzliche mündliche Prüfung** in D und/oder M möglich, wenn 3,0 verfehlt; schriftlich : mündlich = **2 : 1**.
**Bewertung** durch je zwei Lehrkräfte; Unterschleif → Note 6, in schweren Fällen gesamte Prüfung nicht bestanden (§ 25 Abs. 3).
**Vor Prüfungsbeginn** Projektprüfungsnote und relevante JFN mitteilen (§ 25 Abs. 1).

**Rechenbeispiel:** D: JFN 3, P 3 → 12 · M: JFN 4, P 3 → 14 · GPG: JFN 2, P 3 → 10 · Sport: JFN 2, P 2 → 4 · Projekt 2 → 4 · WiB 2 · WPF 3 → Summe 49 : 18 = 2,72 → **bestanden**.

**Andere Bewerber (§ 28):** ohne JFN; D/DaZ + M, zwei aus E/NT/GPG (eines durch Projektprüfung ersetzbar), eines aus Rel/Eth/IU/Sport/Musik/Kunst/Inf/IdG/BF; **Teiler 9**; Zulassungsantrag bis 1. März.

**Wiederholung (§ 27):** nicht bestanden → einmal zum nächsten Termin; bestanden → einmal zur Notenverbesserung.

---

## 8. Abschluss- und Entlasszeugnisse Jgst. 9

| Fall | Zeugnis | Muster MS |
|---|---|---|
| Erfolgreicher Abschluss erreicht (Regelklasse) | **Zeugnis über den erfolgreichen Abschluss der Mittelschule** | Anlage 20 |
| Quali bestanden | **zusätzlich** besonderes **Zeugnis über den qualifizierenden Abschluss**: Gesamtbewertung, Gesamtnoten der Prüfungsfächer (JFN und Prüfung gleich gewichtet), Projektprüfung, JFN WiB und BO-Wahlpflichtfach | Anlage 22 (andere Bewerber: Anlage 23) |
| Quali nicht bestanden | Gesamtnoten der Prüfungsfächer ins Abschluss-/Jahreszeugnis, **soweit keine Verschlechterung** gegenüber der JFN, mit Vermerk (Kap. 6) | § 26 Abs. 2 |
| Englisch im Quali mind. Gesamtnote 4, Quali aber nicht bestanden | **Zeugnis über den Nachweis erforderlicher Englischkenntnisse** für den mittleren Schulabschluss der BS/BFS und den qualifizierten beruflichen Bildungsabschluss | Anlage 30, § 26 Abs. 4 |
| Kein erfolgreicher Abschluss, Vollzeitschulpflicht erfüllt | **Jahreszeugnis mit Berufsschulpflicht-Vermerk** (Kap. 6); keine Ordnungsmaßnahmen; nicht an die Schule zurückgeben | § 18 Abs. 8 |
| Lernzieldifferent unterrichtete Schüler/innen (Inklusion) | **Abschlusszeugnis gemäß Art. 30a Abs. 5 Satz 5 BayEUG** mit Beiblatt „Möglichkeiten der beruflichen Eingliederung und zum weiteren Bildungsweg" | Anlage 31 |
| Praxisklasse / Deutschklasse | theorieentlastete Abschlussprüfung; Ø aus D/DaZ, M, Fächerverbund, Projekt (doppelt) : 5 ≤ 4,0 | Anlagen 24, 25; § 22 |
| Nachträglicher Erwerb | Leistungsfeststellung D, M + zwei aus E/WiB/NT/GPG; Ø ≤ 4,00, höchstens ein Fach schlechter als 4 | Anlage 21; § 21 |

**Für alle Abschluss-/Entlasszeugnisse:**
- SMV und freiwillige Tätigkeiten für die Schulgemeinschaft **sollen** vermerkt werden.
- **Keine Ordnungsmaßnahmen.**
- **Nichts, was den Berufseinstieg erschwert.**
- **Abschrift** in die Schülerakte – Aufbewahrung **50 Jahre** (BaySchO § 37, § 40).
- Ausgabe: letzter Unterrichtstag oder per KM-Bekanntmachung festgelegter Termin für Abschlussklassen.

---

## 9. Sonderfälle

- **Nachteilsausgleich:** nie im Zeugnis (BaySchO § 36 Abs. 7). Gewährung durch Schulleitung (GS/MS), Antrag in Textform mit fachärztlichem Zeugnis; bei LRS: schulpsychologische Stellungnahme.
- **Notenschutz:** nur bei körperlich-motorischer Beeinträchtigung, Sprech-/Sprachbehinderung, Autismus mit kommunikativer Störung, Hör-/Sehschädigung, Lese- und/oder Rechtschreibstörung (BaySchO § 34); Vermerk im Zeugnis (Kap. 6). Verzicht auf Notenschutz nur bis Ende der ersten Unterrichtswoche.
- **Sonderpädagogischer Förderbedarf:** Lehrerkonferenz kann mit Zustimmung der Eltern allgemeine Bewertung statt Noten beschließen („i. L."); Förderplan jährlich fortschreiben; MSD beteiligen.
- **Notenaussetzung aus pädagogischen Gründen:** vorübergehend durch Lehrerkonferenz, Eltern vorher anhören.
- **DaZ / nichtdeutsche Muttersprache:** DaZ-Note statt Deutsch (auf Antrag Deutsch); in den ersten zwei Schulbesuchsjahren in Deutschland können unzureichende Deutschleistungen beim Vorrücken unberücksichtigt bleiben.
- **Unterschleif / unentschuldigt versäumter angekündigter Leistungsnachweis / Leistungsverweigerung:** Note 6.

---

## 10. Checklisten

### 10.1 Vor der Zeugnisrunde (Klassenleitung)
- [ ] Zeugnisart je Kind geklärt (LEG oder ZZ; Opt-out-Eltern; Wechsel M-Zug/andere Schule → ZZ)
- [ ] Lehrerkonferenz-Beschlüsse bekannt (LEG, Aussagen zur Lernentwicklung 5–7)
- [ ] Notenschutz-/i. L.-/DaZ-Fälle notiert
- [ ] Noten aus dem Schulmanager vollständig; JFN plausibel
- [ ] Vorrücken/Abschluss berechnet, Gefährdungen erkannt (Jgst. 9: gesondertes Schreiben!)
- [ ] Fachlehrkräfte an edoop-Frist erinnert

### 10.2 Korrekturlesen
- [ ] Name, Geburtsdatum, Jgst., Schuljahr, Datum korrekt
- [ ] Religionslehre mit Bekenntnis / Ethik
- [ ] Jede Note passt zum Text
- [ ] Keine Diagnosen, kein Nachteilsausgleich, keine unzulässigen Ordnungsmaßnahmen
- [ ] Pflichtvermerke wortgenau (Kap. 6)
- [ ] Jgst. 8/9: keine berufserschwerenden Formulierungen
- [ ] Rechtschreibung, einheitliche Person und Zeitform, Vorname statt „?"
- [ ] Englisch GS ohne Note
- [ ] Schriftart/-größe unverändert, kein Umbruch im Textfeld
- [ ] Eingabe gesperrt, PDF geprüft, Unterschriften (Schulleitung, Klassenleitung), Kenntnisnahme-Feld

### 10.3 Nach der Ausgabe
- [ ] Rücklauf der Kenntnisnahme kontrollieren (nicht bei JZ mit Berufsschulpflicht-Vermerk)
- [ ] Abschriften in Schülerakte (Abschluss-/berechtigende Zeugnisse: 50 Jahre; sonstige: 1 Jahr nach Verlassen)
- [ ] LEG-Protokolle mit Zielvereinbarung ablegen; Überprüfungstermin im Kalender

---

## Quellen
- BayEUG Art. 52: https://www.gesetze-bayern.de/Content/Document/BayEUG-52
- GrSO: https://www.gesetze-bayern.de/Content/Document/BayVSO/true
- MSO: https://www.gesetze-bayern.de/Content/Document/BayMSO/true
- BaySchO: https://www.gesetze-bayern.de/Content/Document/BaySchO2016/true
- Zeugnismuster GS: https://www.gesetze-bayern.de/Content/Document/BayVV_2232_2_K_11648/true
- Zeugnismuster MS: https://www.gesetze-bayern.de/Content/Document/BayVV_2232_3_K_11645/true
- ISB-Dokumentationsbogen LEG (GS): https://www.isb.bayern.de/fileadmin/user_upload/Grundschule/Lernentwicklungsgespraeche/lernentwicklungsgespraech_03.docx
- Ferientermine: https://www.km.bayern.de/termine/ferien-und-feiertage
- edoop Zeugnisprogramm: https://www.edoop.de/funktionen/zeugnisprogramm/ und edoop-Schulinstanz JPW (Vorlagen Zwischenzeugnis Jgst. 9, LEG Jgst. 5–7)
