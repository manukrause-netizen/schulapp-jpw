# SchulApp Version 2 (native App für iPad und Mac)

Version 2 ist eine reine SwiftUI-App ohne eingebettete Web-App. Ihre Daten liegen als verschlüsselte Sync-Datei im persönlichen ByCS-Drive der Lehrkraft. Version 1 (Web-App und `ios-mac/`) bleibt unverändert und ist im Branch `version-1` gesichert.

Plan: Claude Doc „SchulApp Version 2 – Plan native App“.

## Stand: Phase 1 – Sync-Test

Die App enthält bisher nur die Seitenleiste mit den geplanten Modulen und den **Sync-Test**:

1. **Server erkennen:** fragt ohne Anmeldung ab, welche Software hinter ByCS-Drive läuft und welche Anmeldewege es gibt.
2. **WebDAV mit App-Passwort:** meldet sich an, legt den Ordner `SchulApp-Test` an, lädt eine verschlüsselte Testdatei hoch, liest sie wieder, prüft das falsche Passwort und den Konfliktschutz (ETag/If-Match) und löscht alles wieder.
3. **Ersatzweg Dateien-App:** schreibt die Testdatei in einen gewählten Ordner, z. B. den Speicherort der ByCS-Drive-App.

Alle Testdaten sind erfunden. Das Ergebnis lässt sich über „Ergebnis teilen“ kopieren.

## Bauen

`v2/SchulAppV2.xcodeproj` in Xcode 16 oder neuer öffnen, Team unter *Signing & Capabilities* wählen, Ziel „My Mac“ oder ein iPad wählen und starten. Die App heißt „SchulApp 2“ (Bundle-ID `de.jpwtheres.schulapp.v2`) und lässt sich neben Version 1 installieren.

Das Projekt nutzt synchronisierte Ordner: Neue Swift-Dateien im Ordner `SchulAppV2/` gehören automatisch zur App, ein Generator-Skript ist nicht nötig.

## Verschlüsselung

AES-256-GCM (CryptoKit), Schlüssel per PBKDF2-SHA256 mit 600.000 Runden aus dem Sync-Passwort. Dateikopf: `SAJ2`, Version, Runden, 16 Byte Salz. Das App-Passwort fürs ByCS-Drive liegt im Schlüsselbund nur auf diesem Gerät.
