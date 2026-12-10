# SchulApp JPW

Lehrer-App und Schüler-App der Johann-Peter-Wagner-Mittelschule Theres.

- `index.html` – Lehrer-App: https://manukrause-netizen.github.io/schulapp-jpw/
- `schueler.html` – Schüler-App „Mein Hausaufgabenheft“: https://manukrause-netizen.github.io/schulapp-jpw/schueler.html
- `pdf.html` – In PDF umwandeln (Word, Excel, Bilder, Text → PDF), mit Speichern in ByCS-Drive über das Austeil-Lesezeichen: https://manukrause-netizen.github.io/schulapp-jpw/pdf.html
- `ios-mac/` – Xcode-Projekt: die Lehrer-App als native App für iPad, iPhone und Mac (Anleitung in `ios-mac/README.md`)

Hinweise

- Diese Adressen sind vorläufig. Künftig laufen die Apps auf dem Serverspace der Gemeinde (Upload-Paket mit `sync.php` und lokalen Bibliotheken bei der Systembetreuung).
- Die Apps starten leer, ohne Beispieldaten. Daten der Lehrkräfte werden auf dem Gerät mit dem Passwort der App-Sperre verschlüsselt. Mit der Anmeldung (dienstliche ByCS-E-Mail, Code per E-Mail) liegen sie zusätzlich Ende-zu-Ende-verschlüsselt auf dem Schulserver – der Server sieht nur unlesbaren Inhalt.
- Solange die App auf GitHub Pages liegt, läuft die Anmeldung im **Testmodus**: Der Schulserver wird im Browser nachgespielt, der Code erscheint direkt in der App. Nur mit Beispieldaten testen.
- Die Schüler-App wird nur über den QR-Code der Klassenlehrkraft eingerichtet.
- `sync.php` und `config.php` (Schulschlüssel) liegen bewusst nicht in diesem öffentlichen Repository.
