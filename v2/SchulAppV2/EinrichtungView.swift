import SwiftUI
import UniformTypeIdentifiers

// Erster Start (Wunsch Manu 18.12.2026): Infoscreen mit den Voraussetzungen (ByCS: Konto, Drive, Klassen,
// Lehrkräfte, Sync), Hinweise zu Datenschutz und Sicherheit, dann Schritt für Schritt Ordner und Sync-Passwort.
// Danach führt ErsteinrichtungAssistent (ErsteinrichtungAssistent.swift) durch Schule, Klassen, Stundenplan usw.

/// Einrichtung: Infoscreen, Datenschutz, Ordner im ByCS-Drive wählen und Sync-Passwort festlegen.
struct EinrichtungView: View {
    /// Infoscreen und Datenschutzhinweise wurden auf diesem Gerät schon bestätigt.
    static let hinweiseKey = "v2.einrichtungHinweiseGelesen"
    /// Mindestlänge eines neuen Sync-Passworts.
    static var mindestlaenge: Int { SyncStore.passwortMindestlaenge }

    enum Schritt: Int, CaseIterable {
        case willkommen, datenschutz, ordner, passwort, geraet
        var titel: String {
            switch self {
            case .willkommen: return "Was du brauchst"
            case .datenschutz: return "Datenschutz und Sicherheit"
            case .ordner: return "Ordner im ByCS-Drive"
            case .passwort: return "Sync-Passwort"
            #if os(iOS)
            case .geraet: return "Gerätecode und Face ID"
            #else
            case .geraet: return "Anmeldepasswort und Touch ID"
            #endif
            }
        }
    }

    @EnvironmentObject private var store: SyncStore
    @State private var schritt: Schritt =
        UserDefaults.standard.bool(forKey: EinrichtungView.hinweiseKey) ? .ordner : .willkommen
    @State private var gelesen = UserDefaults.standard.bool(forKey: EinrichtungView.hinweiseKey)
    /// Hinweise schon früher bestätigt (z. B. anderer Ordner): Einrichtung beginnt beim Ordner.
    @State private var nurOrdner = UserDefaults.standard.bool(forKey: EinrichtungView.hinweiseKey)
    @State private var ordner: URL?
    @State private var vorhanden = false
    @State private var pruefe = false
    @State private var waehlen = false
    @State private var typen: [UTType] = [.folder]
    @State private var passwort = ""
    @State private var wiederholung = ""
    @State private var laeuft = false
    @State private var fehler: String?
    @State private var impressum = false
    /// Schritt Gerätecode: Code vorhanden und Face ID / Code einmal bestätigt.
    @State private var geraetOK = false
    @State private var geraetPruefe = false
    @State private var geraetMeldung: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var passwortOK: Bool {
        vorhanden ? !passwort.isEmpty : (passwort.count >= Self.mindestlaenge && passwort == wiederholung)
    }

    private var ordnerOK: Bool {
        guard let ordner, !pruefe else { return false }
        return !SyncStore.istDatei(ordner) || vorhanden
    }

    private var weiterErlaubt: Bool {
        switch schritt {
        case .willkommen: return true
        case .datenschutz: return gelesen
        case .ordner: return ordnerOK
        case .passwort: return ordnerOK && passwortOK
        case .geraet: return ordnerOK && passwortOK && geraetOK && !laeuft
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            kopf
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch schritt {
                    case .willkommen: willkommen
                    case .datenschutz: datenschutz
                    case .ordner: ordnerSchritt
                    case .passwort: passwortSchritt
                    case .geraet: geraetSchritt
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.horizontal, 24).padding(.vertical, 20)
                .frame(maxWidth: .infinity)
                .id(schritt)
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                  removal: .opacity))
            }
            fuss
        }
        .background(Palette.grund.ignoresSafeArea())
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.3), value: schritt)
        .fileImporter(isPresented: $waehlen, allowedContentTypes: typen) { result in
            guard case .success(let url) = result else { return }
            ordner = url
            fehler = nil
            pruefe = true
            Task {
                vorhanden = await SyncStore.hatSyncDatei(in: url)
                pruefe = false
            }
        }
        // Erste Einrichtung: Sperre ruht (noch keine Daten); der Schritt Gerätecode ersetzt sie.
        .onAppear { AppSperre.shared.setzeEinrichtung(true) }
        .onDisappear { AppSperre.shared.setzeEinrichtung(false) }
        .sheet(isPresented: $impressum) {
            NavigationStack {
                ImpressumView()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { impressum = false } } }
            }
            #if os(macOS)
            .frame(minWidth: 560, minHeight: 560)
            #endif
        }
    }

    // MARK: Kopf und Fuß

    private var kopf: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                AppSymbol(groesse: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Willkommen bei Lehrerpult").font(.title2.bold())
                    Text("Schritt \(schritt.rawValue + 1) von \(Schritt.allCases.count): \(schritt.titel)")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            HStack(spacing: 6) {
                ForEach(Schritt.allCases, id: \.self) { s in
                    Capsule()
                        .fill(s.rawValue <= schritt.rawValue ? Palette.petrol : Color.secondary.opacity(0.25))
                        .frame(height: 5)
                }
            }
            .accessibilityHidden(true)
        }
        .frame(maxWidth: 680)
        .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }

    private var fuss: some View {
        VStack(spacing: 8) {
            if let fehler, schritt == .passwort || schritt == .geraet {
                Label(fehler, systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(Palette.terrakotta)
                    .frame(maxWidth: 680, alignment: .leading)
            }
            HStack(spacing: 12) {
                if schritt != .willkommen && !(schritt == .ordner && nurOrdner) {
                    Button { zurueck() } label: {
                        Label("Zurück", systemImage: "chevron.left").frame(minWidth: 90)
                    }
                    .buttonStyle(.bordered)
                    .disabled(laeuft)
                }
                Spacer()
                Button { weiter() } label: {
                    HStack(spacing: 8) {
                        if laeuft { ProgressView().controlSize(.small) }
                        Text(schritt == .geraet ? "Einrichten" : (schritt == .willkommen ? "Los geht’s" : "Weiter"))
                        if schritt != .geraet { Image(systemName: "chevron.right") }
                    }
                    .frame(minWidth: 140)
                }
                .buttonStyle(.borderedProminent)
                .tint(Palette.petrol)
                .disabled(!weiterErlaubt)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .frame(maxWidth: 680)
        }
        .padding(.horizontal, 24).padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    private func zurueck() {
        if let s = Schritt(rawValue: schritt.rawValue - 1) { schritt = s }
    }

    private func weiter() {
        if schritt == .datenschutz { UserDefaults.standard.set(true, forKey: Self.hinweiseKey) }
        if schritt == .geraet {
            Task { await einrichten() }
        } else if let s = Schritt(rawValue: schritt.rawValue + 1) {
            schritt = s
        }
    }

    // MARK: Schritt 1 – Voraussetzungen

    private var willkommen: some View {
        Group {
            Text("Lehrerpult ist dein digitales Lehrerpult für Unterricht, Klassen, Noten und Termine. Deine Daten liegen verschlüsselt in deinem persönlichen ByCS-Drive, so hast du auf iPad und Mac denselben Stand. Bevor es losgeht, prüfe bitte, ob alles da ist:")
                .foregroundStyle(.secondary)

            InfoKarte(symbol: "person.badge.key", farbe: Palette.blau, titel: "ByCS-Konto als Lehrkraft") {
                Punkt("Du brauchst dein Konto der BayernCloud Schule (ByCS) mit der Rolle Lehrkraft.")
                Punkt("Damit meldest du dich im ByCS-Drive an. Die App braucht dafür kein eigenes Konto.")
            }

            InfoKarte(symbol: "externaldrive.badge.icloud", farbe: Palette.himmel, titel: "ByCS-Drive auf diesem Gerät") {
                #if os(macOS)
                Punkt("Das ByCS-Drive-Desktopprogramm (ownCloud) ist installiert, angemeldet und synchronisiert. Dein Drive liegt im Finder, meist unter „bycsdrive/Persönlich“.")
                #else
                Punkt("Die App „ByCS Drive“ ist installiert (App Store bzw. Self Service) und angemeldet.")
                Punkt("In der Dateien-App erscheint „ByCS Drive“ unter „Speicherorte“. Falls nicht: Dateien → Durchsuchen → … → Bearbeiten → „ByCS Drive“ einschalten.")
                #endif
                Punkt("Lege unter „Persönlich“ einen Ordner „SchulApp“ an. Diesen Ordner wählst du gleich und später auf allen Geräten.")
            }

            InfoKarte(symbol: "person.3", farbe: Palette.salbei, titel: "Klassen und Lehrkräfte über ByCS") {
                Punkt("Schülernamen übernimmst du aus den ByCS-Klassengruppen oder trägst sie selbst ein bzw. liest sie aus Excel, CSV oder PDF ein.")
                Punkt("Als Klassenleitung legst du die Klasse aus der App im ByCS-Drive an: Space „Klasse 7a“ nur für Lehrkräfte und Space „Hausaufgaben 7a“ fürs Schülerheft. Dazu musst du im ByCS-Drive Spaces anlegen dürfen.")
                Punkt("Fachlehrkräfte lädst du dort ein. Sie übernehmen Klasse und Schülerliste in ihre App und sehen die Hausaufgaben und Proben aller Lehrkräfte der Klasse. Auch sie brauchen dafür Lehrerpult.")
                Punkt("Das Schülerheft funktioniert, wenn die Schülerinnen und Schüler ein ByCS-Konto haben und in den Space „Hausaufgaben …“ ihrer Klasse eingeladen sind.")
            }

            InfoKarte(symbol: "arrow.triangle.2.circlepath.icloud", farbe: Palette.petrol, titel: "Sync zwischen deinen Geräten") {
                Punkt("Alle Geräte nutzen denselben Ordner und dasselbe Sync-Passwort. Abgeglichen wird automatisch beim Start, nach Änderungen und alle 5 Minuten.")
                Punkt("Ein Internetzugang ist nur für den Abgleich nötig. Ohne Netz arbeitest du mit der verschlüsselten Kopie auf dem Gerät weiter.")
            }

            InfoKarte(symbol: "calendar.badge.plus", farbe: Palette.terrakotta, titel: "Optional, aber praktisch") {
                Punkt("Schulmanager Online: dein persönliches Kalender-Abo für Termine und Klassenarbeiten.")
                Punkt("Dienstmail (mail.schule.bayern.de): Zugangsdaten, wenn du die Mails in der App lesen willst.")
            }

            InfoKarte(symbol: "ipad.and.iphone", farbe: Palette.senf, titel: "Dienst- oder Privatgerät") {
                Punkt("Auf einem Dienstgerät der Schule kannst du direkt starten.")
                Punkt("Auf einem privaten Gerät dürfen personenbezogene Daten von Schülerinnen und Schülern nur mit Genehmigung der Schulleitung verarbeitet werden. Kläre das bitte vorher.")
            }
        }
    }

    // MARK: Schritt 2 – Datenschutz und Sicherheit

    private var datenschutz: some View {
        Group {
            Text("Lehrerpult verarbeitet Daten von Schülerinnen und Schülern. So schützt die App diese Daten, und darauf achtest du selbst:")
                .foregroundStyle(.secondary)

            InfoKarte(symbol: "lock.shield", farbe: Palette.gruen, titel: "So schützt die App deine Daten") {
                Punkt("Alles wird mit AES-256 verschlüsselt, bevor es ins ByCS-Drive gelangt. Auch die Kopie auf dem Gerät ist verschlüsselt.")
                Punkt("Der Schlüssel entsteht aus deinem Sync-Passwort. Das Passwort liegt nur im Schlüsselbund dieses Geräts, nie im ByCS-Drive.")
                Punkt("Die App sperrt sich beim Start und wenn du sie eine Weile verlässt. Entsperrt wird mit Face ID, Touch ID oder Gerätecode. Die Zeit stellst du unter Einstellungen → Sync ein.")
                Punkt("Exporte wie Zeugnis- oder Notenlisten-PDFs werden nur kurz geschützt zwischengespeichert und beim Sperren gelöscht.")
                Punkt("Es gibt keinen Server des Entwicklers, kein Benutzerkonto, kein Tracking und keine Werbung. Verbindungen bestehen nur zu ByCS-Drive, Dienstmail und deinen Kalender-Abos.")
            }

            InfoKarte(symbol: "person.2.badge.gearshape", farbe: Palette.salbei, titel: "Was andere sehen") {
                Punkt("Ins Schülerheft gehen nur Hausaufgaben, Probentermine und der Klassenstundenplan, keine Schülerdaten.")
                Punkt("Im Space „Klasse …“ stehen für eingeladene Lehrkräfte nur Namen und Fächerwahl. Noten sieht nur die Klassenleitung.")
                Punkt("Förderbedarf, Adressen, Telefonnummern, Medikamente, Beobachtungen und Noten verlassen die verschlüsselte Sync-Datei nie.")
            }

            InfoKarte(symbol: "hand.raised", farbe: Palette.terrakotta, titel: "Darauf achtest du") {
                Punkt("Sperre dein Gerät mit Code bzw. Face ID oder Touch ID und lass es nicht entsperrt liegen.")
                Punkt("Merke dir dein Sync-Passwort gut. Ohne es kann niemand die Daten öffnen, auch du nicht. Es lässt sich nicht zurücksetzen.")
                Punkt("Trage nur ein, was du für Unterricht und Erziehung brauchst (Datensparsamkeit).")
                Punkt("Exporte (PDF, Excel) und Listen aus der Schulverwaltung nicht unverschlüsselt im Drive oder auf dem Gerät liegen lassen. Abo-Links aus dem Schulmanager nicht weitergeben.")
                Punkt("Verantwortlich für die Schülerdaten bleibt die Schule. Nutze die App im Rahmen ihrer Vorgaben.")
            }

            Button { impressum = true } label: {
                Label("Impressum & Datenschutz lesen", systemImage: "info.circle")
            }
            .buttonStyle(.borderless)

            Toggle(isOn: $gelesen) {
                Text("Ich habe die Hinweise zu Datenschutz und Sicherheit gelesen.").font(.body.weight(.medium))
            }
            #if os(macOS)
            .toggleStyle(.checkbox)
            #endif
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))
        }
    }

    // MARK: Schritt 3 – Ordner

    private var ordnerSchritt: some View {
        Group {
            #if os(macOS)
            Text("Wähle den Ordner „SchulApp“ im ByCS-Drive-Ordner des Desktopprogramms, z. B. „bycsdrive/Persönlich/SchulApp“. Auf allen Geräten denselben Ordner wählen.")
                .foregroundStyle(.secondary)
            #else
            Text("Tippe auf „Ordner wählen“, links auf „ByCS Drive“, dann „Persönlich“ → „SchulApp“ und auf „Öffnen“. Auf allen Geräten denselben Ordner wählen.")
                .foregroundStyle(.secondary)
            #endif

            VStack(alignment: .leading, spacing: 12) {
                Button { typen = [.folder]; waehlen = true } label: {
                    Label(ordner.map { SyncStore.istDatei($0) ? "Anderen Ordner wählen …" : $0.lastPathComponent }
                          ?? "Ordner im ByCS-Drive wählen …", systemImage: "folder")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered).controlSize(.large)
                #if os(iOS)
                Button { typen = [.data]; waehlen = true } label: {
                    Label(ordner.flatMap { SyncStore.istDatei($0) ? $0.lastPathComponent : nil }
                          ?? "Vorhandene Sync-Datei wählen …", systemImage: "doc.badge.ellipsis")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered).controlSize(.large)
                #endif

                if pruefe { ProgressView("Wird geprüft …") }
                else if let ordner, SyncStore.istDatei(ordner) {
                    Label(vorhanden ? "Sync-Datei gefunden. Die App übernimmt diese Daten."
                                    : "Diese Datei lässt sich nicht lesen. Bitte die Datei „SchulApp.sync“ wählen.",
                          systemImage: vorhanden ? "checkmark.circle" : "exclamationmark.triangle")
                        .foregroundStyle(vorhanden ? Palette.salbei : Palette.terrakotta)
                } else if ordner != nil {
                    Label(vorhanden ? "Hier liegt schon eine Sync-Datei. Du verbindest ein weiteres Gerät, die App übernimmt diese Daten."
                                    : "Hier wird eine neue Sync-Datei angelegt. Das ist richtig, wenn du die App zum ersten Mal einrichtest.",
                          systemImage: vorhanden ? "checkmark.circle" : "plus.circle")
                        .foregroundStyle(Palette.salbei)
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))

            #if os(iOS)
            Text("Lässt sich der Ordner unter „ByCS Drive“ nicht antippen, wähle mit „Vorhandene Sync-Datei wählen …“ direkt die Datei „SchulApp.sync“ in diesem Ordner. Sie entsteht, wenn du die App zuerst am Mac einrichtest.")
                .font(.footnote).foregroundStyle(.secondary)
            #endif
            Text("Die App merkt sich den Ordner. Ein Passwort fürs ByCS-Drive braucht sie nicht.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    // MARK: Schritt 4 – Sync-Passwort

    private var passwortSchritt: some View {
        Group {
            Text(vorhanden
                 ? "Gib das Sync-Passwort ein, das du auf deinem ersten Gerät festgelegt hast."
                 : "Lege ein Sync-Passwort fest. Damit wird die Datei verschlüsselt. Ohne dieses Passwort kann niemand die Daten öffnen, auch du nicht.")
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                SecureField(vorhanden ? "Sync-Passwort" : "Neues Sync-Passwort (mind. \(Self.mindestlaenge) Zeichen)", text: $passwort)
                    #if os(iOS)
                    .textContentType(vorhanden ? .password : .newPassword)
                    #endif
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.large)
                if !vorhanden {
                    SecureField("Sync-Passwort wiederholen", text: $wiederholung)
                        #if os(iOS)
                        .textContentType(.newPassword)
                        #endif
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.large)
                    if !passwort.isEmpty && passwort.count < Self.mindestlaenge {
                        Text("Noch \(Self.mindestlaenge - passwort.count) Zeichen.").font(.footnote).foregroundStyle(.secondary)
                    } else if !wiederholung.isEmpty && passwort != wiederholung {
                        Text("Die Passwörter stimmen nicht überein.").font(.footnote).foregroundStyle(Palette.terrakotta)
                    }
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))

            if !vorhanden {
                InfoKarte(symbol: "key", farbe: Palette.ocker, titel: "Gutes Sync-Passwort") {
                    Punkt("Nimm einen Satz oder mehrere Wörter, z. B. drei Wörter mit Zahl. Länger ist sicherer als kompliziert.")
                    Punkt("Nicht dasselbe Passwort wie für ByCS oder die Dienstmail.")
                    Punkt("Notiere es an einem sicheren Ort. Auf jedem weiteren Gerät gibst du es einmal ein.")
                }
            }
        }
    }

    private func einrichten() async {
        guard let ordner else { return }
        laeuft = true
        defer { laeuft = false }
        let erstesGeraet = !vorhanden
        do {
            try await store.einrichten(ordner: ordner, passwort: passwort)
            UserDefaults.standard.set(true, forKey: Self.hinweiseKey)
            // Geführte Ersteinrichtung nur beim ersten Einrichten auf diesem Gerät, nicht beim Ordnerwechsel.
            if UserDefaults.standard.object(forKey: ErsteinrichtungAssistent.modusKey) == nil {
                ErsteinrichtungAssistent.starten(erstesGeraet: erstesGeraet)
            }
        } catch {
            fehler = error.localizedDescription
            // Meist ein falsches Sync-Passwort: zurück zu diesem Schritt.
            schritt = .passwort
        }
    }

    // MARK: Schritt 5 – Gerätecode und Face ID

    private var geraetSchritt: some View {
        Group {
            #if os(iOS)
            Text("Lehrerpult enthält sensible Schülerdaten. Deshalb lässt sich die App nur mit Gerätecode und Face ID öffnen. Ohne Gerätecode kommt niemand an die Daten, auch du nicht.")
                .foregroundStyle(.secondary)
            InfoKarte(symbol: "faceid", farbe: Palette.petrol, titel: "So richtest du es ein") {
                Punkt("Einstellungen → Face ID & Code → Code aktivieren (am besten 6 Ziffern oder mehr).")
                Punkt("Danach dort Face ID einrichten.")
                Punkt("Zurück zu Lehrerpult und unten auf „Prüfen“ tippen.")
            }
            #else
            Text("Lehrerpult enthält sensible Schülerdaten. Deshalb lässt sich die App nur nach Anmeldung mit Touch ID oder deinem Mac-Passwort öffnen.")
                .foregroundStyle(.secondary)
            InfoKarte(symbol: "touchid", farbe: Palette.petrol, titel: "So richtest du es ein") {
                Punkt("Systemeinstellungen → Touch ID & Passwort: Anmeldepasswort festlegen und Touch ID einrichten.")
                Punkt("Zurück zu Lehrerpult und unten auf „Prüfen“ klicken.")
            }
            #endif

            HStack(spacing: 12) {
                Button {
                    geraetPruefe = true
                    geraetMeldung = nil
                    Task {
                        let r = await AppSperre.shared.geraetPruefen()
                        geraetOK = r.ok
                        geraetMeldung = r.meldung
                        geraetPruefe = false
                    }
                } label: {
                    HStack(spacing: 8) {
                        if geraetPruefe { ProgressView().controlSize(.small) }
                        Label(geraetOK ? "Bestätigt" : "Prüfen", systemImage: geraetOK ? "checkmark.circle.fill" : "lock.shield")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(geraetPruefe || geraetOK)
                if geraetOK {
                    Text("Alles bereit. Jetzt „Einrichten“ wählen.").font(.callout).foregroundStyle(.secondary)
                }
            }
            if let m = geraetMeldung {
                Label(m, systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(Palette.terrakotta)
            }
        }
    }
}

// MARK: - Bausteine

/// Karte mit farbigem Symbol, Titel und Aufzählung (Infoscreen und Ersteinrichtung).
struct InfoKarte<Inhalt: View>: View {
    let symbol: String
    let farbe: Color
    let titel: String
    @ViewBuilder let inhalt: () -> Inhalt

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Palette.symbolWeiss)
                .frame(width: 42, height: 42)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(farbe))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(titel).font(.headline)
                inhalt()
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))
        .accessibilityElement(children: .combine)
    }
}

/// Aufzählungspunkt in einer InfoKarte.
struct Punkt: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("•").foregroundStyle(.secondary)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout)
    }
}
