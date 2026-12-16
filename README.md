# SchulApp JPW – Lehrerpult und Schülerheft

Apps für Lehrkräfte und Schülerinnen und Schüler der Mittelschule (Jahrgangsstufen 5–9), entwickelt an der Johann-Peter-Wagner-Mittelschule Theres. Die Inhalte richten sich nach dem bayerischen LehrplanPLUS Mittelschule.

## Überblick

| App | Für | Ordner | Plattform |
|---|---|---|---|
| **Lehrerpult** (Version 2) | Lehrkräfte | [`v2/`](v2/README.md) | native App für iPad und Mac (SwiftUI) |
| **Schülerheft** (Version 2) | Schülerinnen und Schüler | [`v2-schueler/`](v2-schueler/README.md) | native App für iPad und iPhone (SwiftUI) |
| Lehrer-App (Version 1) | Lehrkräfte | `index.html`, [`ios-mac/`](ios-mac/README.md) | Web-App, auch als App verpackt |
| Schüler-App „Mein Hausaufgabenheft“ (Version 1) | Schülerinnen und Schüler | `schueler.html` | Web-App |
| In PDF umwandeln | Lehrkräfte | `pdf.html` | Web-App |

Aktiv weiterentwickelt werden **Lehrerpult** und **Schülerheft**. Version 1 bleibt lauffähig, bekommt aber keine neuen Funktionen mehr.

## Lehrerpult (Version 2)

Native App für iPad und Mac ohne eingebettete Web-App und ohne externe Bibliotheken. Module (Auswahl): Heute, Unterricht/Lehrnachweis, Schüler (Noten, Beobachtungen, Notizen, Elterngespräche), Noten mit Zeugniserstellung und Qualimodus, Listen, Tafel, Hausaufgaben, Proben, Kalender, Belehrungen, ByCS-Drive mit Austeilen und Korrigieren, Dienstmail.

- Die Daten liegen als **verschlüsselte Sync-Datei** (AES-256-GCM) in einem Ordner im persönlichen ByCS-Drive der Lehrkraft und zusätzlich verschlüsselt auf dem Gerät. Mac und iPad gleichen sich darüber ab.
- Hausaufgaben und Probentermine gehen über einen Projekt-Space je Klasse im ByCS-Drive an das Schülerheft, **ohne Schülerdaten**.
- Schulneutral: Schulname, Ort und Logo für Exporte trägt jede Lehrkraft unter Einstellungen → Schule ein.

Details, Module und Datenformat: [`v2/README.md`](v2/README.md).

## Schülerheft (Version 2)

Digitales Hausaufgabenheft: Startseite mit Kacheln (Hausaufgaben, nächste Probe, To-do, Ferien, Spruch des Tages), Hausaufgaben und Proben der Lehrkräfte aus dem ByCS-Drive, eigene Einträge und To-dos. Eigene Einträge und Häkchen bleiben nur auf dem Gerät.

Details: [`v2-schueler/README.md`](v2-schueler/README.md).

## Version 1 (Web-App)

- Lehrer-App: https://manukrause-netizen.github.io/schulapp-jpw/
- Schüler-App: https://manukrause-netizen.github.io/schulapp-jpw/schueler.html (Einrichtung nur über den QR-Code der Klassenlehrkraft)
- In PDF umwandeln (Word, Excel, Bilder, Text → PDF, Speichern in ByCS-Drive über das Austeil-Lesezeichen): https://manukrause-netizen.github.io/schulapp-jpw/pdf.html

Hinweise zu Version 1:

- Die Adressen auf GitHub Pages sind vorläufig. Künftig laufen die Web-Apps auf dem Serverspace der Gemeinde (Upload-Paket mit `sync.php` und lokalen Bibliotheken bei der Systembetreuung).
- Die Apps starten leer, ohne Beispieldaten. Daten der Lehrkräfte werden auf dem Gerät mit dem Passwort der App-Sperre verschlüsselt. Mit der Anmeldung (dienstliche ByCS-E-Mail, Code per E-Mail) liegen sie zusätzlich Ende-zu-Ende-verschlüsselt auf dem Schulserver; der Server sieht nur unlesbaren Inhalt.
- Solange die App auf GitHub Pages liegt, läuft die Anmeldung im **Testmodus**: Der Schulserver wird im Browser nachgespielt, der Code erscheint direkt in der App. Nur mit Beispieldaten testen.
- `sync.php` und `config.php` (Schulschlüssel) liegen bewusst nicht in diesem öffentlichen Repository.

## Branches und Sicherungen

| Branch | Inhalt |
|---|---|
| `main` | aktueller Stand (Version 2 und Version 1) |
| `version-1` | Stand vom 11.12.2026, Version 1 vor dem Start von Version 2 |
| `LehrerpultV1` / `SchülerheftV1` | Lehrerpult und Schülerheft vor dem neuen Hierarchie-Design (16.12.2026) |

Änderungen kommen nur per Pull Request nach `main`.

## Bauen und installieren

1. `v2/SchulAppV2.xcodeproj` (Lehrerpult) bzw. `v2-schueler/Hausaufgabenheft.xcodeproj` (Schülerheft) in Xcode 16 oder neuer öffnen.
2. Unter *Signing & Capabilities* das eigene Team wählen, Gerät wählen, starten.
3. **Die Team-ID nie committen.** Sie bleibt nur in der lokalen `project.pbxproj` (`DEVELOPMENT_TEAM`, im Repository leer). Vor jedem Commit `git diff` der `project.pbxproj` prüfen.

Bundle-IDs: `de.jpwtheres.schulapp.v2` (Lehrerpult), `de.jpwtheres.hausaufgabenheft.v2` (Schülerheft). Mit einem kostenlosen Apple-Team läuft die App 7 Tage und muss dann neu aufgespielt werden. Die Verteilung an Schul-iPads soll über Jamf laufen (braucht das Apple Developer Program der Schule).

**Ferien** stehen in `v2/SchulAppV2/Schuljahr.swift` und `v2-schueler/Hausaufgabenheft/Schuljahr.swift`. Zum neuen Schuljahr beide anpassen.

## Datenschutz

- Keine echten Schülerdaten in Code, Tests oder Beispielen.
- Keine fremden Server, kein Tracking, keine Werbung, keine externen Bibliotheken.
- Lehrerpult: Daten nur auf dem Gerät und verschlüsselt im persönlichen ByCS-Drive der Lehrkraft. Schlüssel aus dem Sync-Passwort, das das Gerät nicht verlässt.
- Schülerheft: liest nur Hausaufgaben und Probentermine aus dem ByCS-Drive; eigene Einträge bleiben auf dem Gerät. Anmeldung über die ByCS-Seite, das Passwort sieht die App nie.

Impressum und Datenschutzhinweis stehen in beiden Apps unter Einstellungen → **Impressum & Datenschutz** und für die Web-App in [`impressum.html`](impressum.html).

## Impressum

Siehe [`impressum.html`](impressum.html).

© Manuel Krause
