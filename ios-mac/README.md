# SchulApp JPW als native App (iPad, iPhone und Mac)

Dieser Ordner enthält ein Xcode-Projekt, das die Lehrer-App (`index.html` im Hauptordner) als echte App für iPad, iPhone und Mac verpackt. Die Web-App ist **in die App eingebaut**. Beim Bauen nimmt Xcode jedes Mal automatisch die aktuelle `index.html` aus dem Repository mit, eine zweite Kopie gibt es nicht.

## Was die App anders macht als die Web-App

| | Web-App (Web Clip / Dock) | Native App |
|---|---|---|
| Schulmanager, Mail, Moodle, Messenger … | Mac: öffnet immer Safari | öffnet **in der App**. Oben steht in jedem Modul eine schmale Leiste: SchulApp, dann alle Direktlinks aus dem Schnellzugriff als kleine quadratische Symbole (auch eigene Links und geänderte Adressen), dahinter sonstige offene Seiten. Ein Punkt darunter zeigt: Dienst ist offen und bleibt geladen. Gedrückt halten bzw. Rechtsklick → „Schließen“ |
| ByCS-Drive und „In PDF umwandeln“ | Safari | ebenfalls als **Tab**. Im ByCS-Drive-Tab gibt es oben den Knopf **„Austeilen“**: Er startet das Austeiltool direkt, ganz ohne Lesezeichen. |
| Anmeldungen in den Diensten | bleiben in Safari | bleiben 7 Tage erhalten, auch nach dem Beenden. Auf Wunsch merkt sich die App die Anmeldedaten im Schlüsselbund und trägt sie automatisch ein. |
| Daten der Lehrer-App (localStorage) | im Browser | dauerhaft in der App |
| Exporte (PDF, CSV, Sicherung) | Download | iPad: Teilen-Blatt („In Dateien sichern“), Mac: „Sichern“-Dialog |
| Ohne Internet | lädt nicht | App startet, Dienste und Synchronisation brauchen Internet |

Am Code der Web-App ändert sich fast nichts. Die App meldet sich bei der Web-App über `window.SCHULAPP_NATIVE` an (Plattform, Version, Adresse des Schulservers). In der App entfällt deshalb der Einrichtungsassistent fürs Austeil-Lesezeichen.

## Immer hell

Die native App läuft immer im hellen Modus, auch wenn Mac oder iPad dunkel eingestellt sind, damit sie zu den hellen Seiten von Schulmanager und ByCS passt. Die Web-App folgt weiter der Systemeinstellung.

## Drei Designs

- **Module (Standard):** Alles steht als normales Modul in der Seitenleiste der Lehrer-App: oben Heute, **Klassenbuch** (eigener Stundenplan; eine Stunde antippen öffnet das Schulmanager-Klassenbuch), die Schulmanager-Bereiche **Nachrichten, Elternbriefe, Fehlzeiten, Beurlaubung**, dann Kalender (Spiegelung des Schulmanager-Kalenders) und die übrigen Module; darunter ohne eigene Überschrift ByCS-Dashboard, ByCS-Drive, ByCS-Mail, ByCS-Messenger, AIS.chat, ByCS-Lernplattform und PDF mit eigenen Symbolen und roten Zählern. Ein Dienst öffnet rechts neben der Seitenleiste und bleibt geladen, wenn man das Modul wechselt. Die Schulmanager-Bereiche teilen sich eine Anmeldung; die App lädt die Schulmanager-Startseite und tippt den passenden Menüpunkt an (heißt ein Menüpunkt im Schulmanager einmal anders, in `SM_MODS` in `index.html` anpassen). Auf dem iPhone steht alles unter „Weitere“. Darstellung wählen: Einstellungen → „Design wählen …“.
- **Dock und Widgets:** Die Direktlinks stehen unten in einem schwebenden Glas-Dock. Ein Dienst öffnet sich als schwebendes Fenster über der Lehrer-App (Knöpfe: Ausblenden, Zurück/Vor, Neu laden, Austeilen bei ByCS-Drive, Vergrößern, „…“ mit Safari/Schließen). Ausgeblendete Fenster bleiben geladen; Esc oder ein Tipp daneben blendet aus, ⌘W schließt den Dienst. Der Knopf **„Widgets“** zeigt alle Dienste als Widgets mit Zählern für ByCS-Mail und ByCS-Messenger.
- **Klassisch:** das erste Design mit Leiste oben und Tabs im ganzen Fenster.
- Umschalten: im Design „Module“ unter Einstellungen → „Design wählen …“; sonst SchulApp-Symbol gedrückt halten bzw. Rechtsklick → „Design“, auf dem Mac auch im Menü „Darstellung“. Alle Funktionen gibt es in allen Designs.

## Einmalig: App auf dem Mac bauen und starten

Du brauchst **Xcode 16 oder neuer** (Xcode → Über Xcode).

1. **Repository auf den Mac holen.** Xcode öffnen, im Startfenster *Clone Git Repository …* wählen (oder Menü *Integrate → Clone …*) und diese Adresse eingeben:
   `https://github.com/manukrause-netizen/schulapp-jpw.git`
   Als Ordner z. B. *Dokumente* wählen. Solange der Pull Request noch nicht übernommen ist, im Klon-Dialog den Branch `claude/project-thread-jl0t15` auswählen, danach `main`.
2. **Projekt öffnen:** im Finder `schulapp-jpw/ios-mac/SchulAppJPW.xcodeproj` doppelklicken.
3. **Apple-ID eintragen:** Menü *Xcode → Settings … → Accounts*, unten links **+**, *Apple Account*, mit deiner Apple-ID anmelden.
4. **Signieren:** Links im Navigator ganz oben auf das blaue Projekt **SchulAppJPW** klicken, unter *Targets* **SchulAppJPW** wählen, Reiter **Signing & Capabilities**:
   - *Automatically manage signing* ist angehakt.
   - Bei *Team* dein Team wählen (z. B. „Manu … (Personal Team)“).
   - Meldet Xcode, dass der *Bundle Identifier* `de.jpwtheres.schulapp` schon vergeben ist, hänge etwas an, z. B. `de.jpwtheres.schulapp.mk`.
5. **Auf dem Mac starten:** Oben in der Mitte als Ziel **My Mac** wählen und auf ▶︎ klicken (oder ⌘R). Beim ersten Mal fragt macOS evtl. nach dem Schlüsselbund-Passwort – *Immer erlauben*.
6. **Dauerhaft auf dem Mac behalten:** Im Navigator *Products → SchulAppJPW.app* mit Rechtsklick *Show in Finder*, die App in den Ordner *Programme* ziehen und von dort ins Dock legen.

## Auf das iPad bringen (zum Testen)

1. iPad per USB-C-Kabel an den Mac anschließen und auf dem iPad *Vertrauen* tippen.
2. Auf dem iPad: *Einstellungen → Datenschutz & Sicherheit → Entwicklermodus* einschalten, iPad neu starten und bestätigen. (Der Punkt erscheint erst, wenn das iPad einmal mit Xcode verbunden war.)
3. In Xcode oben als Ziel das **iPad** wählen und ▶︎ klicken.
4. Beim ersten Start auf dem iPad: *Einstellungen → Allgemein → VPN & Geräteverwaltung →* deine Apple-ID → *Vertrauen*.

Mit der kostenlosen Apple-ID (Personal Team) läuft die App auf dem iPad **7 Tage**, danach einfach wieder ▶︎ in Xcode. Dienst-iPads, die über Jamf verwaltet werden, erlauben den Entwicklermodus eventuell nicht. Dann zuerst ein privates Gerät verwenden.

## Neue Version der Lehrer-App einbauen

Ändert sich `index.html` im Repository:

1. In Xcode *Integrate → Pull …* (holt die neuesten Dateien von GitHub).
2. ▶︎ klicken. Die neue `index.html` ist automatisch eingebaut.

Vor einer Verteilung über Jamf zusätzlich die Version erhöhen: Target *SchulAppJPW → General → Version* (z. B. 1.1) und *Build* (z. B. 2).

## Daten aus der Web-App übernehmen

Die native App hat ihren eigenen Speicher, sie sieht die Daten aus Safari oder dem Web Clip nicht. Zum Umziehen in der Web-App unter *Sicherung* eine Sicherungsdatei exportieren und in der nativen App wieder einspielen. Für Tests nur Beispieldaten verwenden.

## Später: Verteilung an das Kollegium über Jamf School

1. **Apple Developer Program** für die Schule (bzw. den Sachaufwandsträger) beantragen. Für Bildungseinrichtungen kann die Jahresgebühr erlassen werden (*Fee Waiver* beim Apple-Developer-Support anfragen). Wichtig: Konto als Organisation, nicht privat.
2. In Xcode das Team der Schule auswählen, Bundle Identifier endgültig festlegen.
3. *Product → Archive*, dann *Distribute App → App Store Connect*.
4. In App Store Connect die App als **Custom App** (*Preise und Verfügbarkeit → Private Verteilung*) für die Organisations-ID der Schule im **Apple School Manager** freigeben.
5. Im Apple School Manager unter *Apps und Bücher* Lizenzen holen, in **Jamf School** synchronisieren und den Lehrkräften zuweisen (iPad und Mac).

### Einstellungen per Jamf vorgeben (ohne neues App-Update)

Die App liest zwei optionale Schlüssel aus der verwalteten App-Konfiguration (iPad) bzw. einem Konfigurationsprofil für die App (Mac):

```xml
<dict>
  <key>ServerURL</key>
  <string>https://…/schulapp/sync.php</string>
  <key>WebBase</key>
  <string>https://…/schulapp/</string>
</dict>
```

- `ServerURL`: Adresse von `sync.php` auf dem Schulserver (Hausaufgaben, Proben, Kalender-Spiegel, verschlüsselter Abgleich). Leer = wie bisher auf GitHub.
- `WebBase`: Online-Ordner der Web-App. Von dort wird `pdf.html` geladen. Standard ist GitHub Pages.

Die Standardwerte stehen in `SchulAppJPW/AppConfig.swift`.

## Gut zu wissen

- **Internet nötig für:** PDF-Export, QR-Codes und Silbentrennung (Bausteine werden aus dem Netz nachgeladen), Schulmanager & Co., Synchronisation.
- **Anmeldelink per Dienstmail:** Ein Link aus der Mail öffnet den Browser, nicht die App. In der App deshalb den **Code** aus der Mail eingeben.
- **Benachrichtigungen:** Webseiten in der App können keine Push-Mitteilungen schicken (Apple-Vorgabe). Für Mitteilungen die Schulmanager- und Messenger-App bzw. Apple Mail nutzen. Solange die SchulApp offen ist, zeigt ein Tab einen roten Zähler, wenn die Seite ungelesene Nachrichten im Titel meldet (z. B. „(3) Posteingang“). Auf dem Mac steht die Summe zusätzlich am Dock-Symbol.
- **Anmeldedaten:** Nach der ersten Anmeldung fragt die App „Anmeldedaten merken?“. Gespeichert wird nur im Schlüsselbund dieses Geräts, die Webseiten selbst kommen nicht an die Daten. Löschen: SchulApp-Symbol oben gedrückt halten (Mac: Rechtsklick) → „Gespeicherte Anmeldedaten löschen“.
- **Schüler-App:** bleibt unverändert Web Clip. Die Hülle ließe sich später für `schueler.html` wiederverwenden.
- **Datenschutz:** Die App sendet nichts zusätzlich. Daten liegen wie bisher lokal auf dem Gerät bzw. gehen nur über `sync.php`.

## Aufbau

| Datei | Aufgabe |
|---|---|
| `SchulAppJPWApp.swift` | App-Start, Hauptfenster (Mac: genau ein Fenster) |
| `AppModel.swift` | hält die Haupt-WebView und die Tabs |
| `ModulesView.swift` | Design „Module“: Dienst neben der Seitenleiste, Nachrichten der Lehrer-App (`schulappNav`) |
| `ModernView.swift` | Design „Dock und Widgets“, Umschalter |
| `MainWebController.swift` | Lehrer-App: Links, Downloads, Dialoge |
| `BrowserModel.swift`, `BrowserView.swift` | Tabs für geöffnete Seiten (Leiste, Vor/Zurück, Safari) |
| `LinkPolicy.swift` | Regeln: App / In-App-Browser / Safari / System |
| `BundleSchemeHandler.swift` | liefert die eingebaute `index.html` unter `schulapp://app/` aus |
| `WebConfig.swift`, `AppConfig.swift` | Einstellungen, Jamf-Schlüssel |
| `AustTool.swift` | Knopf „Austeilen“ im ByCS-Drive-Tab (Code kommt aus der eingebauten `index.html`) |
| `WebDialogs.swift`, `DownloadHandler.swift`, `Platform.swift` | alert/confirm/prompt, Exporte, Safari öffnen |
