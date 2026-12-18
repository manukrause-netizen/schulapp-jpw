# Schülerheft – Mein Hausaufgabenheft (Schüler-App zu Version 2)

Native SwiftUI-App für iPad und iPhone der Schülerinnen und Schüler. Gegenstück zur Lehrer-App `v2/` (Lehrerpult). Den Schulnamen bekommt die App aus den Klassen-Dateien der Lehrkräfte (Feld `schule`). Ordner, Target und Bundle-ID heißen weiter `Hausaufgabenheft` bzw. `de.jpwtheres.hausaufgabenheft.v2`.

## Funktionen

- **Ersteinrichtung (erster Start, `EinrichtungView.swift`):** kindgerecht in sechs Schritten: Hallo (was die App kann, was man braucht), Deine Daten (Datenschutz, Haken „Ich habe das gelesen.“), Mit ByCS anmelden (oder später), Deine Klasse (sucht den Space „Hausaufgaben …“ und zeigt, was schon da ist), Spruch oder Witz, So geht’s (Tipps). Geräte, auf denen die App schon Daten geladen hat, überspringen sie. Wieder aufrufbar: Einstellungen → „Einführung noch einmal ansehen“.
- **Übersicht (Startseite):** keine Reiterleiste, sondern große antippbare Kacheln (Hausaufgaben, Nächste Probe, To-do, Ferien, Spruch des Tages, wechselt täglich: 53 belegte Sportlersprüche oder 53 kindgerechte Witze in Zitate.swift, Auswahl in den Einstellungen); Einstellungen über den kleinen „…“-Knopf oben rechts; ein Tipp öffnet den Bereich, „‹ Übersicht“ führt zurück. In der Hausaufgaben-Kachel lässt sich direkt abhaken. Inhalt: offene Hausaufgaben bis zum nächsten Schultag mit Fortschritt, nächste Probe, Ferien-Countdown in **Schultagen** (heute mitgezählt, Wochenenden und Ferien nicht, wie `schultageBis()` in Version 1), offene To-dos. In den Ferien ein Ferien-Gruß mit den Tagen bis zur Schule.
- **Hausaufgaben:** von den Lehrkräften übertragen und eigene, abhaken, „Offen | Erledigt“.
- **Stundenplan:** Klassenstundenplan, den eine Lehrkraft im Lehrerpult anlegt (Unterricht → „…“ → Klassenstundenplan). Kachel in der Übersicht mit den Stunden von heute (nach der letzten Stunde: nächster Schultag, laufende Stunde hervorgehoben); erscheint erst, wenn ein Plan da ist. Ganze Woche: iPad als Raster Mo–Fr, iPhone Tag für Tag. Liegen mehrere Pläne vor, gilt der zuletzt geänderte.
- **Proben:** Probentermine der Klasse (Klassenarbeiten aus dem Schulmanager-Kalender der Lehrkräfte) und eigene Einträge.
- **To-do:** eigene Liste, optional mit Datum.
- **Einstellungen:** Klasse, ByCS-Anmeldung, Einführung, „Jetzt laden“, Spruch oder Witz, Ferienübersicht, Impressum & Datenschutz (`Impressum.swift`, gleicher Inhalt wie `impressum.html` im Hauptordner).

## Wie die Hausaufgaben ankommen

```
Lehrer-App (v2)                         ByCS-Drive                          Schüler-App
Hausaufgaben/Proben ändern  ──PUT──▶  Space „Hausaufgaben 7a“  ◀──lesen──  „Mein Hausaufgabenheft“
(je Lehrkraft eine Datei)              lk-xxxxxxxxxx.json                  (ByCS-Anmeldung der Schüler)
```

- Je Klasse ein **Projekt-Space „Hausaufgaben <Klasse>“** im ByCS-Drive. Anlegen in der Lehrer-App unter **Sync → Schüler-App**: Space anlegen, Schüler aus der Klassenliste im ByCS-Verzeichnis suchen und mit **Leserechten** einladen, Kolleginnen und Kollegen mit **Bearbeitungsrechten**.
- Jede Lehrkraft schreibt automatisch (5 Sekunden nach jeder Änderung, nur wenn sich etwas geändert hat) die Datei `<kennung>.json` in den Space. Die Kennung liegt in der Sync-Datei der Lehrkraft (`einstellungen.schuelerApp`), ist also auf Mac und iPad gleich.
- Inhalt (`Klassenfeed.swift`, in beiden Apps gleich): Klasse, optional Name der Lehrkraft, Hausaufgaben (Fach, Aufgabe, gestellt, fällig; letzte 14 bis nächste 60 Tage) kommende Probentermine und optional den Klassenstundenplan (`stundenplan`: Fach, Lehrkraft, Raum je Stunde plus Stunden- und Pausenzeiten der Lehrkraft). **Keine Schülerdaten.** Felder wie im Klassen-Feed von `sync.php`.
- Die Schüler-App meldet sich über die ByCS-Seite in einem Browserfenster an (das Passwort sieht die App nie), findet alle Spaces „Hausaufgaben …“, in denen das Kind Mitglied ist, und liest alle `.json`-Dateien. Gleiche Einträge mehrerer Lehrkräfte erscheinen nur einmal.
- Abruf beim Start, beim Zurückkehren in die App, alle 5 Minuten und durch Herunterziehen. Der letzte Stand bleibt auf dem Gerät (offline lesbar).

## Datenschutz

- Häkchen, eigene Hausaufgaben, eigene Proben und To-dos bleiben nur auf dem Gerät (`Application Support/Hausaufgabenheft.json`, Dateischutz „complete“).
- Keine Konten außer dem ByCS-Konto der Schule, keine fremden Server, keine externen Bibliotheken.

## Bauen und verteilen

`v2-schueler/Hausaufgabenheft.xcodeproj` in Xcode öffnen, Team wählen (Team-ID nur lokal, nie committen), iPad wählen, starten. Bundle-ID `de.jpwtheres.hausaufgabenheft.v2`, Anzeigename „Schülerheft“. Neue Swift-Dateien im Ordner `Hausaufgabenheft/` gehören automatisch zur App (synchronisierte Ordner).

Verteilung an Schüler-iPads über Jamf (braucht das Apple Developer Program der Schule).

**Ferien:** stehen in `Hausaufgabenheft/Schuljahr.swift` und in `v2/SchulAppV2/Schuljahr.swift`. Zum neuen Schuljahr beide anpassen.
