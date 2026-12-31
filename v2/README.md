# Lehrerpult – SchulApp Version 2 (native App für iPad und Mac)

Angezeigter Name: **Lehrerpult** (Schüler-App: **Schülerheft**, `v2-schueler/`). Ordner, Target und Bundle-ID heißen weiter `SchulAppV2` bzw. `de.jpwtheres.schulapp.v2`, damit bestehende Installationen erhalten bleiben.

**Schulneutral:** Schulname, Ort und Logo für alle Exporte (Zeugnis, Lehrnachweis, Belehrungsnachweis, Notenlisten, Tafelbild) trägt jede Lehrkraft unter Einstellungen → **Schule** ein (`Schulprofil.swift`, gespeichert in der Sync-Datei). In der App ist kein Schullogo eingebaut.

Version 2 ist eine reine SwiftUI-App ohne eingebettete Web-App. Ihre Daten liegen als verschlüsselte Sync-Datei im persönlichen ByCS-Drive der Lehrkraft. Version 1 (Web-App und `ios-mac/`) bleibt unverändert und ist im Branch `version-1` gesichert.

Plan: Claude Doc „SchulApp Version 2 – Plan native App“.

## Speicherort: Ordner im ByCS-Drive

ByCS-Drive läuft mit ownCloud Infinite Scale und erlaubt WebDAV nur mit Anmeldung über die ByCS-Seite (Test vom 11.12.2026: App-Passwort → 401). Die App schreibt die Sync-Datei deshalb in einen **Ordner, den die Lehrkraft einmal auswählt**:

- **Mac:** im Ordner des ownCloud-Desktop-Programms, z. B. `~/bycsdrive/Persönlich/SchulApp`
- **iPad:** Die Lehrkraft meldet sich in der App im ByCS-Drive an; die App spricht direkt mit dem Server und legt `Persönlich/SchulApp` selbst an. Eine Ordnerwahl über die Dateien-App geht nicht, weil ByCS-Drive dort für andere Apps ausgegraut ist (nur einzelne Dateien sind wählbar). Vorhandene Sync-Dateien findet die App in `SchulApp` und in `<oberster Ordner>/SchulApp`; liegt die Datei woanders, lässt sich `SchulApp.sync` direkt wählen.

Am Mac merkt sich die App den Ordner als Lesezeichen, am iPad den Pfad auf dem Server. Läuft die ByCS-Anmeldung am iPad ab, arbeitet die App mit der lokalen Kopie weiter und meldet unter Einstellungen → ByCS-Drive & Abgleich, dass eine neue Anmeldung nötig ist.

## Stand: Phase 2 – Grundgerüst

- **Einrichtung:** Ordner wählen, Sync-Passwort festlegen (bzw. das vorhandene eingeben, wenn im Ordner schon eine Sync-Datei liegt)
- **Sync-Datei** `SchulApp.sync`: wird gelesen, entschlüsselt, Eintrag für Eintrag mit dem lokalen Stand zusammengeführt (neuester gewinnt, Löschvermerke) und nur bei Unterschieden zurückgeschrieben. Abgleich beim Start, beim Wechsel in den Hintergrund, 3 Sekunden nach jeder Änderung und alle 5 Minuten; am Mac auch mit ⌘S.
- **Lokale Kopie** (ebenfalls verschlüsselt) im App-Container, damit die App offline läuft
- **Einstellungen:** Klassen mit ihren Fächern (LehrplanPLUS Mittelschule), Sync-Status
- Seitenleiste mit den geplanten Modulen (ab Phase 3)

Datenmodell: `Model.swift` (`SyncDocument`, `Klasse`, `Hausaufgabe`, `Probe`). Neue Felder immer optional lesen, damit ältere App-Versionen die Datei weiter öffnen können.

## Tagesablauf und Sicherheit (Dezember 2026)

- **Dein Tag** (`Tagesstart.swift`): „Tag starten“ auf „Jetzt“ öffnet Hausaufgabenkontrolle (mehrere Hausaufgaben zugleich), To-do und Rest des Tages. „Hausaufgabe vergessen“ kommt erst mit **Erledigt** in die Akten, nie von selbst. Einzelne Kinder lassen sich ausnehmen, eine Kontrolle lässt sich auslassen.
- **Suchen oder eintragen** (⌘K, `Schnelleingabe.swift`): Sätze wie „HA 7a Mathe S. 86 Nr. 2 bis Fr“. Vor dem Eintragen steht immer eine Vorschau, bei Unklarem fragt die App nach.
- **Noten:** Zelle antippen, dann Ziffer um Ziffer (auch mit Tastatur, 0 = keine Note). Notensystem 1 bis 6.
- **Überblick, Sitzplan, Mitarbeit** (`Klassenraum.swift`) im Ort Klassen, Gesprächsblatt für Eltern in der Schülerakte.
- **Rückgängig, Papierkorb, Sicherungen** (`Sicherheit.swift`): Rückgängig für die letzten 20 Aktionen seit dem Start, Papierkorb 7 Tage, verschlüsselte Sicherungen auf dem Gerät für 14 Tage (Einstellungen → Sicherungen und Papierkorb).
- **Konfliktkopien** (`Konfliktkopien.swift`): Liegt am Mac eine „conflicted copy“ neben der Sync-Datei, führt die App sie beim Abgleich von selbst zusammen (neuere Fassung je Eintrag, vorher Sicherung, rückgängig machbar). Kopien mit unbekannten Klassen nur auf Nachfrage. Gelöscht werden die Dateien nur von Hand.
- **Versionsprüfung:** `SyncDocument.aktuelleVersion` (jetzt 2). Ist die Sync-Datei neuer als die App, wird sie weder gelesen noch überschrieben. Bei neuen Feldern, die eine ältere App verlieren würde, die Zahl erhöhen. Apps vor Version 2 des Formats prüfen das noch nicht: alle Geräte zusammen aktualisieren.

## Klassenstundenplan (Modul Unterricht)

`KlassenStundenplanView.swift`: Unterricht → „…“ → **Klassenstundenplan …**. Stundenplan der Schüler einer Klasse mit allen Fächern, Lehrkraft und Raum (`SyncDocument.klassenStunden`, Datensatz `KlassenStunde`). „Meine Stunden übernehmen“ trägt die eigenen Stunden der Klasse aus dem festen Stundenplan ein. Der Plan geht mit Stunden- und Pausenzeiten als Feld `stundenplan` in die Klassendatei (`Klassenfeed.swift`) und erscheint im Schülerheft. Schickt schon eine andere Lehrkraft einen neueren Plan für die Klasse, kann man ihn übernehmen; das Schülerheft zeigt immer den zuletzt geänderten.

## Modul Dienstmail

`MailView.swift`: Outlook im Web (`mail.schule.bayern.de/owa`) in der App. Die App lädt die Dienstmail beim Start im Hintergrund und fragt jede Minute über die Outlook-Schnittstelle der angemeldeten Seite (`/owa/service.svc`, GetFolder/FindItem) die ungelesenen Mails im Posteingang ab; klappt das nicht, liest sie die Zahl aus der Ordnerliste. Zähler am Modulnamen, am Mac auch am Dock-Symbol, Heute-Kachel „Neue Mails“.

- Sitzungs-Cookies von `schule.bayern.de` werden 7 Tage aufgehoben, damit die Anmeldung das Beenden der App übersteht.
- Anmeldedaten nur nach Rückfrage im Schlüsselbund dieses Geräts (`dienstmail.benutzer`/`dienstmail.passwort`), nie in der Sync-Datei oder im Repo. Löschen über das Schlüssel-Menü im Modul.
- Absender und Betreff bleiben nur im Arbeitsspeicher.
- Links in Mails öffnen im Browser, Anhänge werden gespeichert (Mac) bzw. geteilt (iPad).

## Modul Schulmanager

`SchulmanagerView.swift`: Schulmanager Online in der App (Schreibtisch → Schulmanager). Alle Links auf `schulmanager-online.de` (Direktlinks, Kalender, Proben) öffnen dort statt im Browser. Die Anmeldung bleibt auf dem Gerät; die App speichert keine Zugangsdaten. Die Kachel „Schulmanager-Nachrichten“ auf „Jetzt“ liest nur die Zahl der ungelesenen Nachrichten vom Knopf in der Kopfleiste (`#messagesButtonToggle`), keine Absender oder Inhalte. Baut der Schulmanager seine Seite um, zeigt die Kachel keine Zahl.

## Modul Tafel

`TafelModel.swift`, `TafelView.swift`, `TafelBausteine.swift`, `TafelTon.swift`: das Whiteboard der Version 1 nativ.

- Mehrere Tafelbilder (neu, Kopie, umbenennen, löschen, „nur für Klasse …“), Klassenfilter; liegen als `tafeln` in der Sync-Datei (Zeichnung als Striche, Bilder als JPEG ≤ 1200 px).
- Fläche 1280 × 720, wird passend skaliert. Bausteine an der Kopfleiste verschieben, am Griff unten rechts vergrößern (rastet auf 10 ein).
- Zeichnen: 5 Farben, Fein/Mittel/Dick, Radierer, Rückgängig, Alles löschen.
- Präsentieren: iPad Vollbild, Mac eigenes Fenster im Vollbild (Esc beendet); Zeichnen auch in der Präsentation.
- Export als PNG, PDF (A4 quer) oder Tafelbild-Datei (JSON); Import liest auch Tafelbild-Dateien der Web-App (ohne deren Zeichnung).
- Bausteine: Uhr, Countdown, Text/Aufgabe, Bild, QR-Code (Core Image), Heute vorzulegen, Arbeitsphase, Ampel, Punktestand, Timer (Signalton), Würfel, Glücksrad, Kopfrechnen, Klangkulisse (Rauschen über AVAudioEngine), Klassenziel, Dienste, Stimmung, Abstimmung, Geräuschbudget, Wer ist fertig?, Gruppen, Notizzettel. Der V1-Baustein „Sitzplan“ fehlt, solange V2 kein Sitzplan-Modul hat.
- Abstimmung (`AbstimmungBaustein.swift`): acht Vorlagen (`AbstimmungsVorlage`), Frage und 2 bis 8 Antworten änderbar, Abstimmen durch Tippen an der Tafel, auf Wunsch verdeckt. „QR-Code“ lässt die Klasse am eigenen Gerät abstimmen (`AbstimmungServer.swift`): Das Lehrergerät liefert die Seite selbst im gleichen WLAN aus (HTTP, Port 8765), ohne Internet und ohne fremden Dienst, eine Stimme je Gerät (Zufallsnummer als Cookie, nur im Arbeitsspeicher). Trennt das WLAN die Geräte voneinander (Client-Isolation), geht das nicht. Gespeichert werden nur Zahlen, keine Namen.

## Bauen

`v2/SchulAppV2.xcodeproj` in Xcode 16 oder neuer öffnen, Team unter *Signing & Capabilities* wählen, Ziel „My Mac“ oder ein iPad wählen und starten. Die App heißt „Lehrerpult“ (Bundle-ID `de.jpwtheres.schulapp.v2`) und lässt sich neben Version 1 installieren. Die Team-ID nur lokal eintragen, nie committen.

Das Projekt nutzt synchronisierte Ordner: Neue Swift-Dateien im Ordner `SchulAppV2/` gehören automatisch zur App, ein Generator-Skript ist nicht nötig.

## Impressum und Datenschutz

`Impressum.swift`: Einstellungen → **Impressum & Datenschutz** (Anbieter, Kontakt, Haftungs- und Datenschutzhinweis). Gleicher Inhalt wie `impressum.html` im Hauptordner und `v2-schueler/Hausaufgabenheft/Impressum.swift`; bei Änderungen alle drei anpassen. Copyright auf Exporten: `Copyright.swift`.

## Verschlüsselung

AES-256-GCM (CryptoKit), Schlüssel per PBKDF2-SHA256 mit 600.000 Runden aus dem Sync-Passwort. Dateikopf: `SAJ2`, Version, Runden, 16 Byte Salz. Das Sync-Passwort liegt im Schlüsselbund nur auf diesem Gerät; der abgeleitete Schlüssel wird während der Laufzeit zwischengespeichert.
