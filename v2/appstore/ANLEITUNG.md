# Lehrerpult als Custom App fürs Kollegium

Ziel: Das Lehrerpult erscheint **nicht** im öffentlichen App Store, sondern nur im Apple School Manager (ASM) der eigenen Schule. Von dort verteilt die Systembetreuung es über **Jamf School** auf die Dienst-iPads.

Die Store-Version läuft **nur auf dem iPad** (Entscheidung 20.12.2026). Der Mac bleibt im Projekt und kann später als zweite Plattform dazukommen.

## Wer macht was

| Schritt | Wer | Dauer |
|---|---|---|
| 1. Apple-Entwicklerkonto | **Manu** | ca. 1–2 Tage (Prüfung durch Apple) |
| 2. Organisations-ID der Schule | **ASM-Administrator** (Systembetreuung bzw. Sachaufwandsträger) | 5 Minuten |
| 3. App-Eintrag in App Store Connect | **Manu** | 30 Minuten |
| 4. Hochladen | **Manu** am Mac (Skript oder Xcode) | 15 Minuten |
| 5. Screenshots, Texte, Prüfhinweise | **Manu** (Claude kann Screenshots im Simulator erzeugen) | 30 Minuten |
| 6. Prüfung | **Apple** | meist 1–3 Tage |
| 7. Lizenzen holen und verteilen | **ASM- und Jamf-Administrator** | 15 Minuten |

Vorher klären: **Schulleitung und Datenschutzbeauftragte/r** sollten dem Einsatz zustimmen (die App verarbeitet Schülerdaten, die Datenschutzhinweise liegen unter `anleitungen/` bzw. in der App unter Einstellungen → Impressum & Datenschutz).

---

## 1. Apple-Entwicklerkonto (Manu)

Das kostenlose „Personal Team“, mit dem die App bisher per Kabel aufs iPad kommt, reicht für den App Store **nicht**. Nötig ist das **Apple Developer Program**.

**Empfehlung: als Einzelperson anmelden (99 € pro Jahr).**

1. developer.apple.com/programs/enroll → „Start your enrollment“ mit deiner Apple-ID (Zwei-Faktor-Anmeldung muss an sein).
2. Art: **Individual / Einzelperson**, Name wie im Ausweis.
3. Bezahlen, Bestätigungsmail abwarten (meist am selben oder nächsten Tag).
4. Danach unter developer.apple.com → Account → **Membership details** die **Team-ID** (10 Zeichen) notieren.

In App Store Connect und im ASM erscheinst dann du als Anbieter. Das passt zum Impressum (Anbieter: du privat, Anschrift c/o Schule).

**Gebührenbefreiung (fee waiver):** Apple erlässt die 99 € nur **Organisationen** (gemeinnützige Organisation, anerkannte Bildungseinrichtung, Behörde), **nicht Einzelpersonen**. Eine bayerische Mittelschule ist selbst keine eigene juristische Person; anmelden müsste sich der Sachaufwandsträger (Gemeinde, Schulverband oder Landkreis) als Organisation mit **D-U-N-S-Nummer**, danach Antrag unter developer.apple.com/support/fee-waiver. Das dauert Wochen und braucht die Zustimmung des Trägers. Für den Test mit dem Kollegium deshalb erst als Einzelperson starten. Wechselt die App später zu einem Organisationskonto, lässt sie sich in App Store Connect übertragen („App Transfer“).

## 2. Organisations-ID der Schule (ASM-Administrator)

Die Organisations-ID bestimmt, welche Schule die App sehen darf. Ein Administrator des Apple School Manager der Schule (meist Systembetreuung oder Landratsamt, das auch Jamf School betreut):

1. school.apple.com anmelden.
2. Unten links auf den eigenen Namen → **Einstellungen** → **Registrierungsinformationen**.
3. Im ersten Abschnitt „Organisationsinformationen“ steht die **Organisations-ID** (Zahl). Diese an Manu schicken.

Text zum Weiterleiten:

> Ich möchte unsere eigene Lehrer-App „Lehrerpult“ als Custom App nur für unsere Schule bereitstellen und über Jamf School auf die Dienst-iPads verteilen. Dafür brauche ich die Organisations-ID unseres Apple School Manager (Einstellungen → Registrierungsinformationen → Organisationsinformationen). Sobald Apple die App freigegeben hat, erscheint sie bei euch unter „Apps und Bücher“ → „Angepasste Apps“; dann bitte kostenlose Lizenzen für unseren Standort holen und per Jamf School auf die Lehrer-iPads verteilen.

## 3. App-Eintrag in App Store Connect (Manu)

appstoreconnect.apple.com → **Apps** → **+** → **Neue App**:

| Feld | Eintrag |
|---|---|
| Plattform | **iOS** |
| Name | **Lehrerpult** (falls vergeben: „Lehrerpult JPW“; der Name auf dem Home-Bildschirm bleibt „Lehrerpult“) |
| Primäre Sprache | Deutsch |
| Bundle-ID | **de.jpwtheres.schulapp.v2** (erscheint in der Liste, nachdem das Skript in Schritt 4 einmal gelaufen ist; sonst vorher unter developer.apple.com → Identifiers anlegen) |
| SKU | `lehrerpult-v2` (frei wählbar, nur intern) |
| Benutzerzugriff | Vollzugriff |

Dann im App-Eintrag:

**Preise und Verfügbarkeit**
- Preis: **0 € (kostenlos)**
- **App-Verteilungsmethoden → Privat**, Typ **Organisations-ID**, die ID aus Schritt 2 eintragen.
- Wichtig: Das geht **nur vor der ersten Freigabe**. Eine öffentlich freigegebene App lässt sich nicht mehr auf privat umstellen.

**App-Datenschutz**
- Datenschutzrichtlinie (URL): `https://manukrause-netizen.github.io/schulapp-jpw/impressum.html` (vorher im Browser prüfen, ob die Seite erreichbar ist)
- „Erfassen Sie oder Ihre Drittanbieter Daten von dieser App?“ → **Nein, wir erfassen keine Daten**. Begründung: Alle Daten bleiben auf dem Gerät bzw. in der verschlüsselten Sync-Datei im persönlichen ByCS-Drive der Lehrkraft; nichts geht an dich als Anbieter. Das deckt sich mit dem Datenschutz-Manifest `SchulAppV2/PrivacyInfo.xcprivacy`.

**App-Informationen**
- Kategorie: **Bildung** (zweite: Produktivität)
- Altersfreigabe: Fragebogen überall „Nein / Keine“ → 4+. Bei „Uneingeschränkter Webzugriff“ **Nein** (die App öffnet nur ByCS-Drive und die Dienstmail).
- Inhaltsrechte: keine fremden Inhalte.

**Verschlüsselung (Export-Compliance):** Ist in der App schon beantwortet (`ITSAppUsesNonExemptEncryption = NO`), Apple fragt beim Hochladen nicht mehr. Die App nutzt nur Verschlüsselung, die in iOS eingebaut ist (HTTPS, AES-GCM aus CryptoKit für die Sync-Datei) und wird nur in Deutschland verteilt. Fragt App Store Connect trotzdem einmal nach, „nur Verschlüsselung des Betriebssystems“ bzw. „Standardverfahren“ wählen; keine Unterlagen hochladen.

## 4. Hochladen (Manu am Mac)

Einmalig:
1. Xcode → **Einstellungen → Accounts**: Apple-ID anmelden; das neue, bezahlte Team muss erscheinen (Name ohne „Personal Team“).
2. Im Repo-Ordner die Datei `v2/appstore/team.local` anlegen und **nur die Team-ID** hineinschreiben. Die Datei steht in `.gitignore` und wird nie committet.

Jedes Mal (Terminal, im Ordner `~/Developer/schulapp-jpw` auf dem gewünschten Stand):

```
git pull
v2/appstore/hochladen.sh
```

Das Skript baut eine Release-Version fürs iPad, signiert sie mit deinem Team, zählt die Build-Nummer automatisch hoch (Datum + Uhrzeit, z. B. 202612201015) und lädt sie zu App Store Connect hoch. Archive landen in `~/Developer/lehrerpult-appstore`. Nach 10–30 Minuten erscheint der Build in App Store Connect unter **TestFlight**.

Alternative ohne Terminal: in Xcode oben „Any iOS Device (arm64)“ wählen, **Product → Archive**, im Organizer **Distribute App → App Store Connect → Upload**. Dann unter *Signing & Capabilities* das bezahlte Team wählen und **vor dem nächsten Commit** wieder zurücksetzen (Team-ID nie committen).

Mögliche Fehlermeldung: „An App ID with identifier … is not available“. Dann ist die Bundle-ID noch an das alte Personal Team gebunden. In dem Fall melden, Claude stellt eine neue Bundle-ID ein (z. B. `de.jpwtheres.lehrerpult`). Daten gehen dabei nicht verloren, weil sie in der Sync-Datei liegen; die App muss nur neu eingerichtet werden.

## 5. Screenshots, Texte, Prüfhinweise (Manu)

**Screenshots:** mindestens 1, besser 3–5, für **iPad 13"** (2064 × 2752 oder 2048 × 2732 Pixel). Nur erfundene Daten verwenden. Claude kann sie im Simulator mit dem Demo-Modus erzeugen (erfundene Klassen und Namen).

**Beschreibung** (Vorschlag):

> Lehrerpult ist das digitale Lehrerpult für Lehrkräfte an bayerischen Mittelschulen: Stundenplan und Unterrichtsplanung, Hausaufgaben, Proben und Noten, Zeugnisse, Kalender, Belehrungen, Tafel für den Unterricht sowie Austeilen und Einsammeln über ByCS-Drive. Alle Daten bleiben auf dem Gerät und in einer verschlüsselten Sync-Datei im persönlichen ByCS-Drive der Lehrkraft. Es gibt keine Werbung, kein Tracking und keinen Server des Anbieters.

- Schlüsselwörter: `Lehrer,Schule,Unterricht,Noten,Stundenplan,Hausaufgaben,Mittelschule,Bayern`
- Support-URL: dieselbe Impressum-Seite
- Copyright: `2026 Manuel Krause`

**Hinweise für die App-Prüfung** (Feld „Notes“, auf Englisch, weil die Prüfer international sind):

> Lehrerpult is a private custom app for teachers of one school in Bavaria, Germany. It needs no account. On first launch the setup assistant asks for a folder for the encrypted sync file: please choose any folder under "On My iPad" and set any sync password (e.g. "Test1234"), then confirm the device passcode/Face ID step. All modules work offline with local data. The modules "ByCS-Drive" and "Dienstmail" require school accounts of the Bavarian school cloud (ByCS) and cannot be tested without them; they are optional. No data is sent to the developer.

Kontakt für die Prüfung: Name, Telefon, E-Mail eintragen (wird nur Apple angezeigt). Kein Demo-Account nötig, Feld „Anmeldung erforderlich“ abwählen.

Dann im App-Eintrag den Build aus TestFlight auswählen → **Zur Prüfung einreichen**.

## 6. Optional vorher: TestFlight

Wer vor der Freigabe ein paar Kolleginnen und Kollegen testen lassen will: In App Store Connect unter **TestFlight → Externe Gruppe** anlegen, E-Mail-Adressen eintragen oder einen öffentlichen Link erzeugen. Der erste Build geht kurz in die Beta-Prüfung (meist 1 Tag). Die Kollegen installieren die App „TestFlight“ und darüber das Lehrerpult. Jeder Build läuft 90 Tage. Auf Jamf-verwalteten iPads muss die Systembetreuung TestFlight ggf. erst erlauben.

## 7. Verteilen über Apple School Manager und Jamf School (Administrator)

Nach der Freigabe durch Apple:

1. **Apple School Manager** → **Apps und Bücher** → nach „Lehrerpult“ suchen (erscheint unter **Angepasste Apps**).
2. Standort wählen, Anzahl der Lizenzen eintragen (kostenlos), **Holen**.
3. **Jamf School** → Apps: Die App kommt über das verbundene „Apps und Bücher“-Token (VPP) automatisch in die Liste (ggf. „Synchronisieren“).
4. App der Gerätegruppe der Lehrer-iPads zuweisen (gerätebasierte Zuweisung, dann braucht niemand eine Apple-ID). Automatische Updates einschalten.

Auf iPads, auf denen das Lehrerpult schon per Kabel installiert ist, ersetzt die Jamf-Installation die alte Version (gleiche Bundle-ID). Vorher sicherstellen, dass die Sync-Datei aktuell im ByCS-Drive liegt; danach in der App einmal Ordner und Sync-Passwort eingeben.

## 8. Updates

1. Für eine neue Version in Xcode bzw. im Projekt `MARKETING_VERSION` erhöhen (z. B. 2.0 → 2.1). Die Build-Nummer zählt das Skript selbst hoch.
2. `v2/appstore/hochladen.sh` ausführen.
3. In App Store Connect neue Version anlegen („+ Version oder Plattform“), Build wählen, kurz „Neu in dieser Version“ ausfüllen, einreichen.
4. Nach der Freigabe verteilt Jamf das Update automatisch.

## Was im Repo vorbereitet ist

- `v2/SchulAppV2/PrivacyInfo.xcprivacy`: Datenschutz-Manifest (kein Tracking, keine erfassten Daten, UserDefaults mit Grund CA92.1). Bei neuen „Required Reason APIs“ (z. B. Datei-Zeitstempel, freier Speicherplatz) hier ergänzen, sonst meldet App Store Connect einen Fehler.
- `ITSAppUsesNonExemptEncryption = NO` in den Build-Einstellungen (Export-Compliance).
- `TARGETED_DEVICE_FAMILY = 2`: nur iPad (Mac weiter über `SUPPORTED_PLATFORMS`).
- `v2/appstore/hochladen.sh` und `ExportOptions.plist`: Bauen und Hochladen ohne committete Team-ID.
- App-Icon 1024 × 1024 ohne Transparenz ist vorhanden (`Assets.xcassets/AppIcon.appiconset`).
