import SwiftUI

// Geführte Ersteinrichtung nach dem ersten Anmelden (Wunsch Manu 18.12.2026).
// Erstes Gerät: Schule → Klassen → Stundenplan → ByCS-Drive → Kalender-Abo → Dienstmail → Fertig.
// Weiteres Gerät (Sync-Datei war schon da): nur die Schritte, die je Gerät gelten (ByCS-Drive, Dienstmail).
// Jeder Schritt öffnet die vorhandene Einstellung; überspringen geht immer. Später: Einstellungen → Ersteinrichtung.

struct ErsteinrichtungAssistent: View {
    /// "neu" (erstes Gerät) oder "geraet" (weiteres Gerät); fehlt der Wert, wurde die Ersteinrichtung nie gestartet.
    static let modusKey = "v2.ersteinrichtungModus"
    /// Assistent beim nächsten Start der Oberfläche zeigen.
    static let offenKey = "v2.ersteinrichtungOffen"

    static func starten(erstesGeraet: Bool) {
        UserDefaults.standard.set(erstesGeraet ? "neu" : "geraet", forKey: modusKey)
        UserDefaults.standard.set(true, forKey: offenKey)
    }

    enum Schritt: String, CaseIterable, Identifiable {
        case schule, klassen, stundenplan, drive, kalender, mail, fertig
        var id: String { rawValue }

        var titel: String {
            switch self {
            case .schule: return "Schule"
            case .klassen: return "Klassen und Schüler"
            case .stundenplan: return "Stundenplan und Aufsichten"
            case .drive: return "Im ByCS-Drive anmelden"
            case .kalender: return "Kalender aus dem Schulmanager"
            case .mail: return "Dienstmail"
            case .fertig: return "Fertig"
            }
        }
        var symbol: String {
            switch self {
            case .schule: return "building.columns"
            case .klassen: return "person.3"
            case .stundenplan: return "book.pages"
            case .drive: return "folder"
            case .kalender: return "calendar"
            case .mail: return "envelope"
            case .fertig: return "checkmark.seal"
            }
        }
        var farbe: Color {
            switch self {
            case .schule: return Palette.grau
            case .klassen: return Palette.salbei
            case .stundenplan: return Palette.graublau
            case .drive: return Palette.blau
            case .kalender: return Palette.terrakotta
            case .mail: return Palette.himmel
            case .fertig: return Palette.gruen
            }
        }
        var knopf: String {
            switch self {
            case .schule: return "Schule eintragen …"
            case .klassen: return "Klassen anlegen …"
            case .stundenplan: return "Stundenplan festlegen …"
            case .drive: return "ByCS-Drive öffnen und anmelden …"
            case .kalender: return "Kalender-Abo einfügen …"
            case .mail: return "Dienstmail öffnen und anmelden …"
            case .fertig: return ""
            }
        }
        /// Gilt nur auf diesem Gerät (muss auf jedem Gerät einmal gemacht werden).
        var jeGeraet: Bool { self == .drive || self == .mail }
    }

    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @ObservedObject private var mail = MailBrowser.shared
    @ObservedObject private var byCS = KlassenByCS.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(ErsteinrichtungAssistent.modusKey) private var modus = "neu"
    @State private var schritt: Schritt?
    @State private var offen: Schritt?
    @State private var driveAngemeldet = false

    private var schritte: [Schritt] {
        modus == "geraet" ? [.drive, .mail, .fertig] : Schritt.allCases
    }
    private var aktuell: Schritt { schritt ?? schritte[0] }
    private var index: Int { schritte.firstIndex(of: aktuell) ?? 0 }

    /// Ist der Schritt schon erledigt (soweit die App das erkennen kann)?
    private func erledigt(_ s: Schritt) -> Bool {
        switch s {
        case .schule: return !store.zeugnisVorgaben.schule.trimmingCharacters(in: .whitespaces).isEmpty
        case .klassen: return !store.klassen.isEmpty
        case .stundenplan: return !store.doc.planStunden.aktiv.isEmpty
        case .drive: return driveAngemeldet || !byCS.lehrerSpaces.isEmpty
        case .kalender: return !store.doc.einstellungen.aktiveAbos.isEmpty
        case .mail: return mail.zustand == .angemeldet || mail.gespeicherteAnmeldung
        case .fertig: return true
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                fortschritt
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if aktuell == .fertig { fertig } else { schrittInhalt(aktuell) }
                    }
                    .frame(maxWidth: 640, alignment: .leading)
                    .padding(.horizontal, 24).padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
                    .id(aktuell)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                      removal: .opacity))
                }
                fuss
            }
            .background(Palette.grund.ignoresSafeArea())
            .animation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.3), value: aktuell)
            .navigationTitle("Ersteinrichtung")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Später") { schliessen() }
                        .help("Die Ersteinrichtung findest du jederzeit unter Einstellungen → Ersteinrichtung.")
                }
            }
        }
        .sheet(item: $offen) { s in
            einstellung(s)
                .environmentObject(store)
                .environmentObject(abo)
                #if os(macOS)
                .frame(minWidth: 820, minHeight: 620)
                #endif
        }
        .onChange(of: offen) { _, neu in
            if neu == nil { Task { await drivePruefen() } }
        }
        .task { await drivePruefen() }
        #if os(macOS)
        .frame(minWidth: 620, minHeight: 600)
        #endif
    }

    private func drivePruefen() async {
        driveAngemeldet = await DriveBrowser.shared.token() != nil
    }

    // MARK: Fortschritt, Fuß

    private var fortschritt: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Schritt \(index + 1) von \(schritte.count)").font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                ForEach(schritte) { s in
                    Capsule()
                        .fill(s == aktuell ? Palette.petrol
                              : (erledigt(s) && s != .fertig ? Palette.salbei : Color.secondary.opacity(0.25)))
                        .frame(height: 5)
                }
            }
            .accessibilityHidden(true)
        }
        .frame(maxWidth: 640)
        .padding(.horizontal, 24).padding(.top, 16).padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }

    private var fuss: some View {
        HStack(spacing: 12) {
            if index > 0 {
                Button { schritt = schritte[index - 1] } label: {
                    Label("Zurück", systemImage: "chevron.left").frame(minWidth: 90)
                }
                .buttonStyle(.bordered)
            }
            Spacer()
            if aktuell == .fertig {
                Button { schliessen() } label: { Text("Los geht’s").frame(minWidth: 140) }
                    .buttonStyle(.borderedProminent).tint(Palette.petrol)
                    .keyboardShortcut(.defaultAction)
            } else {
                Button { schritt = schritte[index + 1] } label: {
                    HStack(spacing: 8) {
                        Text(erledigt(aktuell) ? "Weiter" : "Überspringen")
                        Image(systemName: "chevron.right")
                    }
                    .frame(minWidth: 140)
                }
                .buttonStyle(.borderedProminent)
                .tint(erledigt(aktuell) ? Palette.petrol : Palette.grau)
                .keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.large)
        .frame(maxWidth: 640)
        .padding(.horizontal, 24).padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    private func schliessen() {
        UserDefaults.standard.set(false, forKey: Self.offenKey)
        dismiss()
    }

    // MARK: Schritte

    @ViewBuilder private func schrittInhalt(_ s: Schritt) -> some View {
        HStack(spacing: 14) {
            Image(systemName: s.symbol)
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(Palette.symbolWeiss)
                .frame(width: 52, height: 52)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(s.farbe))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(s.titel).font(.title2.bold())
                if s.jeGeraet { Text("Auf jedem Gerät einmal").font(.subheadline).foregroundStyle(.secondary) }
            }
        }

        erklaerung(s)

        Button { offen = s } label: {
            Label(s.knopf, systemImage: s.symbol).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent).tint(s.farbe)
        .controlSize(.large)

        Label(erledigt(s) ? status(s) : "Noch nicht erledigt. Du kannst den Schritt auch überspringen und später nachholen.",
              systemImage: erledigt(s) ? "checkmark.circle.fill" : "circle.dashed")
            .foregroundStyle(erledigt(s) ? Palette.salbei : .secondary)
            .font(.callout)
    }

    private func status(_ s: Schritt) -> String {
        switch s {
        case .schule: return "Eingetragen: \(store.zeugnisVorgaben.schule)"
        case .klassen:
            let n = store.klassen.count
            return n == 1 ? "1 Klasse angelegt." : "\(n) Klassen angelegt."
        case .stundenplan:
            let n = store.doc.planStunden.aktiv.count
            return n == 1 ? "1 Stunde im Stundenplan." : "\(n) Stunden im Stundenplan."
        case .drive: return "Im ByCS-Drive angemeldet."
        case .kalender:
            let n = store.doc.einstellungen.aktiveAbos.count
            return n == 1 ? "1 Kalender eingebunden." : "\(n) Kalender eingebunden."
        case .mail: return "Bei der Dienstmail angemeldet."
        case .fertig: return ""
        }
    }

    @ViewBuilder private func erklaerung(_ s: Schritt) -> some View {
        switch s {
        case .schule:
            InfoKarte(symbol: "doc.text", farbe: Palette.grau, titel: "Wofür?") {
                Punkt("Name und Ort der Schule stehen oben auf Zeugnis, Lehrnachweis, Belehrungsnachweis, Notenlisten und Tafelbildern.")
                Punkt("Optional ein Logo der Schule für die Exporte (am besten PNG mit transparentem Hintergrund).")
            }
        case .klassen:
            InfoKarte(symbol: "person.3.sequence", farbe: Palette.salbei, titel: "So geht’s") {
                Punkt("„+“ → „Aus ByCS …“: Klassengruppe im ByCS-Verzeichnis suchen, Lehrkräfte abwählen, übernehmen. Oder „Leere Klasse“ und Namen eintippen bzw. als Liste einfügen.")
                Punkt("Weitere Angaben (Geburtsdatum, Kontakt, Besonderheiten) aus Excel, CSV oder PDF einlesen.")
                Punkt("Bist du Klassenleitung, „Ich bin Klassenleitung“ einschalten. Über „ByCS“ legst du die Klasse im ByCS-Drive an und lädst Fachlehrkräfte ein.")
                Punkt("Bist du Fachlehrkraft, holst du mit dem Pfeil oben die Klassen, in die dich eine Klassenleitung eingeladen hat.")
                Punkt("Unter „Fächer der Klasse“ alle Fächer laut Stundentafel ankreuzen, dazu die Fächerwahl (Religion/Ethik, Wahlpflicht, Kunst/Musik).")
            }
        case .stundenplan:
            InfoKarte(symbol: "calendar.day.timeline.left", farbe: Palette.graublau, titel: "So geht’s") {
                Punkt("Zuerst „Stunden und Pausen anpassen …“ prüfen, falls eure Zeiten abweichen.")
                Punkt("In eine Zelle tippen und Klasse und Fach wählen, optional einen Raum. Mehrere Klassen oder Fächer gehen auch, z. B. Sport 8a + 9a.")
                Punkt("In eine Pause tippen, um deine Pausenaufsicht einzutragen.")
                Punkt("Der Plan gilt jede Woche. Einzelne Stunden änderst du später in der Wochenansicht im Modul Unterricht.")
            }
            if store.klassen.isEmpty {
                Label("Lege zuerst deine Klassen an, dann kannst du den Stundenplan füllen.", systemImage: "exclamationmark.circle")
                    .font(.callout).foregroundStyle(Palette.terrakotta)
            }
        case .drive:
            InfoKarte(symbol: "key", farbe: Palette.blau, titel: "Wofür?") {
                Punkt("Für Klassen über ByCS, das Schülerheft, Austeilen und Korrigieren meldet sich die App selbst im ByCS-Drive an.")
                Punkt("Melde dich im Fenster mit deinem ByCS-Konto an und schließe es dann mit „Fertig“. Die Anmeldung bleibt erhalten.")
                Punkt("Das ist unabhängig vom Sync-Ordner, der über \(Self.geraetDrive) läuft.")
            }
        case .kalender:
            InfoKarte(symbol: "calendar.badge.plus", farbe: Palette.terrakotta, titel: "So geht’s") {
                Punkt("Im Schulmanager Online (Browser) den Kalender öffnen und auf „Abonnieren“ klicken.")
                Punkt("Die ganze Seite „Adressen für das Abonnement“ markieren, kopieren und hier einfügen. Die App erkennt die Kategorien selbst.")
                Punkt("Kategorien „… Klassenarbeiten“ erscheinen automatisch bei den Probenterminen. Ferien und Feiertage kennt die App schon.")
                Punkt("Die Abo-Links sind persönlich. Sie liegen verschlüsselt in deiner Sync-Datei, bitte nicht weitergeben.")
            }
        case .mail:
            InfoKarte(symbol: "envelope.badge", farbe: Palette.himmel, titel: "So geht’s") {
                Punkt("Mit den Zugangsdaten der Dienstmail (mail.schule.bayern.de) anmelden.")
                Punkt("Auf Wunsch merkt sich die App die Anmeldung im Schlüsselbund dieses Geräts, nicht in der Sync-Datei.")
                Punkt("Danach zeigt „Heute“ neue Mails, und am Modul steht die Zahl ungelesener Mails.")
                Punkt("Du willst die Dienstmail nicht in der App? Dann überspringen und das Modul in den Eigenschaften ausblenden.")
            }
        case .fertig:
            EmptyView()
        }
    }

    private static var geraetDrive: String {
        #if os(macOS)
        "das Desktopprogramm"
        #else
        "die App „ByCS Drive“"
        #endif
    }

    private var fertig: some View {
        Group {
            HStack(spacing: 14) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 44)).foregroundStyle(Palette.gruen)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Geschafft!").font(.title.bold())
                    Text(modus == "geraet"
                         ? "Klassen, Stundenplan, Kalender und Einstellungen kommen aus deiner Sync-Datei."
                         : "Lehrerpult ist eingerichtet.")
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                ForEach(schritte.filter { $0 != .fertig }) { s in
                    Button { schritt = s } label: {
                        HStack(spacing: 12) {
                            Image(systemName: erledigt(s) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(erledigt(s) ? Palette.salbei : .secondary)
                                .font(.title3)
                            Text(s.titel).foregroundStyle(.primary)
                            Spacer()
                            if !erledigt(s) { Text("nachholen").font(.callout).foregroundStyle(.secondary) }
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 12).padding(.horizontal, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if s != schritte.filter({ $0 != .fertig }).last { Divider().padding(.leading, 48) }
                }
            }
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))

            InfoKarte(symbol: "lightbulb", farbe: Palette.ocker, titel: "Gut zu wissen") {
                if modus != "geraet" {
                    Punkt("Weiteres Gerät verbinden: Lehrerpult dort starten, denselben Ordner wählen und dasselbe Sync-Passwort eingeben.")
                    Punkt("Zeugnis-Einstellungen (Schulleitung, Klassenleitung, Zeugnisdatum) findest du im Modul Noten unter Zeugniserstellung.")
                }
                Punkt("Kacheln auf „Heute“ ordnest du über „Bearbeiten“, Module und Schriftgröße unter Einstellungen → Eigenschaften.")
                Punkt("Diese Einrichtung findest du jederzeit unter Einstellungen → Ersteinrichtung.")
            }
        }
    }

    // MARK: Einstellungen im Blatt

    @ViewBuilder private func einstellung(_ s: Schritt) -> some View {
        switch s {
        case .stundenplan: StundenplanVorlageView()
        case .kalender: KalenderAboView()
        case .schule: imBlatt { SchulEinstellungenView() }
        case .klassen: imBlatt { KlassenView() }
        case .drive: imBlatt { DriveView() }
        case .mail: imBlatt { MailView() }
        case .fertig: EmptyView()
        }
    }

    private func imBlatt<V: View>(@ViewBuilder _ inhalt: () -> V) -> some View {
        NavigationStack {
            inhalt()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Fertig") { offen = nil } }
                }
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
        }
    }
}

/// Einstellungen → Ersteinrichtung: Assistent erneut öffnen.
struct ErsteinrichtungKnopf: View {
    var body: some View {
        Button {
            // Von Hand geöffnet: immer alle Schritte zeigen.
            ErsteinrichtungAssistent.starten(erstesGeraet: true)
        } label: {
            Label("Ersteinrichtung", systemImage: "list.bullet.clipboard")
        }
    }
}
