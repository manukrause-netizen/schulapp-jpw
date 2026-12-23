import SwiftUI
import UniformTypeIdentifiers

// Erster Start (Wunsch Manu 18.12.2026, Reihenfolge und Vereinfachung 19.12.2026):
// Kurzer Start mit Fahrplan → Datenschutz (Haken) → 1 Sync-Passwort (Mac: Ordner, iPad: ByCS-Anmeldung; dann Passwort) → 2 Gerät sichern.
// Danach führt ErsteinrichtungAssistent weiter: 3 ByCS-Drive → 4 Dienstmail → 5 Klasse → 6 Stundenplan → 7 Extras.

/// Die Schritte der ganzen Ersteinrichtung, wie sie im Fahrplan oben stehen.
enum Fahrplan {
    static let alle = ["Sync-Passwort", "Gerät sichern", "ByCS-Drive", "Dienstmail", "Klasse", "Stundenplan", "Extras"]
    /// Weiteres Gerät: Klassen, Stundenplan usw. kommen aus der Sync-Datei.
    static let weiteresGeraet = ["Sync-Passwort", "Gerät sichern", "ByCS-Drive", "Dienstmail"]
}

/// Einrichtung: Start, Datenschutz, Sync-Passwort (Ordner im ByCS-Drive + Passwort) und Gerätesperre.
struct EinrichtungView: View {
    /// Infoscreen und Datenschutzhinweise wurden auf diesem Gerät schon bestätigt.
    static let hinweiseKey = "v2.einrichtungHinweiseGelesen"
    /// Mindestlänge eines neuen Sync-Passworts.
    static var mindestlaenge: Int { SyncStore.passwortMindestlaenge }

    enum Schritt: Int, CaseIterable {
        case willkommen, datenschutz, sync, geraet
        var titel: String {
            switch self {
            case .willkommen: return "Los geht’s"
            case .datenschutz: return "Datenschutz"
            case .sync: return "Sync-Passwort"
            #if os(iOS)
            case .geraet: return "Gerät sichern (Code und Face ID)"
            #else
            case .geraet: return "Mac sichern (Passwort und Touch ID)"
            #endif
            }
        }
        /// Position im Fahrplan (nil = Vorbereitung ohne Nummer).
        var fahrplan: Int? {
            switch self {
            case .willkommen, .datenschutz: return nil
            case .sync: return 0
            case .geraet: return 1
            }
        }
    }

    @EnvironmentObject private var store: SyncStore
    @State private var schritt: Schritt =
        UserDefaults.standard.bool(forKey: EinrichtungView.hinweiseKey) ? .sync : .willkommen
    @State private var gelesen = UserDefaults.standard.bool(forKey: EinrichtungView.hinweiseKey)
    /// Hinweise schon früher bestätigt (z. B. anderer Ordner): Einrichtung beginnt beim Sync-Passwort.
    @State private var nurSync = UserDefaults.standard.bool(forKey: EinrichtungView.hinweiseKey)
    @State private var ordner: URL?
    @State private var vorhanden = false
    @State private var pruefe = false
    @State private var waehlen = false
    @State private var typen: [UTType] = [.folder]
    @State private var passwort = ""
    @State private var wiederholung = ""
    @State private var laeuft = false
    @State private var fehler: String?
    /// iPad: Anmeldeseite offen, gefundene Sync-Dateien auf dem Server.
    @State private var driveOffen = false
    @State private var funde: [SyncStore.ServerFund] = []
    @State private var impressum = false
    @State private var mehrInfos = false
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
        case .sync: return ordnerOK && passwortOK
        case .geraet: return ordnerOK && passwortOK && geraetOK && !laeuft
        }
    }

    /// Fahrplan: weiteres Gerät (Sync-Datei schon da) hat weniger Schritte.
    private var fahrplan: [String] { vorhanden ? Fahrplan.weiteresGeraet : Fahrplan.alle }

    var body: some View {
        VStack(spacing: 0) {
            kopf
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch schritt {
                    case .willkommen: willkommen
                    case .datenschutz: datenschutz
                    case .sync: syncSchritt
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
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                AppSymbol(groesse: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lehrerpult einrichten").font(.title2.bold())
                    if let n = schritt.fahrplan {
                        Text("Schritt \(n + 1) von \(fahrplan.count): \(schritt.titel)")
                            .font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        Text(schritt == .willkommen ? "Vorbereitung" : "Vorbereitung: \(schritt.titel)")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            FahrplanLeiste(schritte: fahrplan, aktuell: schritt.fahrplan ?? -1,
                           erledigt: Set((0..<(schritt.fahrplan ?? 0))))
        }
        .frame(maxWidth: 680)
        .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }

    private var fuss: some View {
        VStack(spacing: 8) {
            if let fehler, schritt == .sync || schritt == .geraet {
                Label(fehler, systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(Palette.terrakotta)
                    .frame(maxWidth: 680, alignment: .leading)
            }
            if !weiterErlaubt, let hinweis = fehlendHinweis {
                Text(hinweis).font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: 680, alignment: .trailing)
            }
            HStack(spacing: 12) {
                if schritt != .willkommen && !(schritt == .sync && nurSync) {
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
                        Text(schritt == .geraet ? "Fertig, weiter" : (schritt == .willkommen ? "Los geht’s" : "Weiter"))
                        Image(systemName: "chevron.right")
                    }
                    .frame(minWidth: 160)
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

    /// Sagt, warum „Weiter“ noch grau ist.
    private var fehlendHinweis: String? {
        switch schritt {
        case .willkommen: return nil
        case .datenschutz: return "Setze unten den Haken, dann geht es weiter."
        case .sync:
            #if os(macOS)
            if ordner == nil { return "Wähle zuerst den Ordner (Teil ①)." }
            #else
            if ordner == nil { return pruefe ? nil : "Melde dich zuerst im ByCS-Drive an (Teil ①)." }
            #endif
            if pruefe { return nil }
            if !ordnerOK { return "Bitte die Datei „SchulApp.sync“ wählen." }
            return vorhanden ? "Gib dein Sync-Passwort ein (Teil ②)." : "Lege dein Sync-Passwort fest (Teil ②)."
        case .geraet: return laeuft ? nil : "Tippe zuerst auf „Prüfen“."
        }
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

    // MARK: Start

    private var willkommen: some View {
        Group {
            Text("Hallo! In ein paar Minuten ist Lehrerpult fertig eingerichtet. Die App führt dich Schritt für Schritt, du musst nichts wissen.")
                .font(.title3)

            InfoKarte(symbol: "checklist", farbe: Palette.petrol, titel: "Das brauchst du") {
                Haken("Deine ByCS-Zugangsdaten (Benutzername und Passwort)")
                #if os(macOS)
                Haken("Das Programm „ByCS Drive“ auf diesem Mac, angemeldet")
                Haken("Im ByCS-Drive unter „Persönlich“ einen Ordner „SchulApp“")
                #endif
                Haken("Deine Zugangsdaten für die Dienstmail")
                Haken("Etwa 15 Minuten Zeit")
            }

            InfoKarte(symbol: "map", farbe: Palette.ocker, titel: "So läuft die Einrichtung") {
                ForEach(Array(Fahrplan.alle.enumerated()), id: \.offset) { i, titel in
                    NummerPunkt(i + 1, Self.fahrplanText(i, titel))
                }
                Text("Schritt 1 und 2 sind Pflicht. Alles andere kannst du auch überspringen und später unter Einstellungen nachholen.")
                    .font(.callout).foregroundStyle(.secondary).padding(.top, 4)
            }

            InfoKarte(symbol: "ipad.and.iphone", farbe: Palette.senf, titel: "Privates Gerät?") {
                Punkt("Auf einem privaten Gerät brauchst du für Schülerdaten die Genehmigung deiner Schulleitung. Auf einem Dienstgerät kannst du direkt starten.")
            }

            DisclosureGroup(isExpanded: $mehrInfos) {
                VStack(alignment: .leading, spacing: 8) {
                    Punkt("Deine Daten liegen verschlüsselt in deinem persönlichen ByCS-Drive. So hast du auf iPad und Mac denselben Stand. Abgeglichen wird automatisch.")
                    Punkt("Klassenleitungen legen die Klasse aus der App im ByCS-Drive an und laden Fachlehrkräfte ein. Fachlehrkräfte holen sich die Klasse dann mit einem Tipp.")
                    Punkt("Das Schülerheft bekommt Hausaufgaben, Probentermine und den Klassenstundenplan, keine Schülerdaten.")
                    Punkt("Ohne Internet arbeitest du mit der verschlüsselten Kopie auf dem Gerät weiter.")
                }
                .padding(.top, 8)
            } label: {
                Text("Mehr Infos (für Neugierige)").font(.callout.weight(.medium))
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))
        }
    }

    private static func fahrplanText(_ i: Int, _ titel: String) -> String {
        switch i {
        #if os(iOS)
        case 0: return "Im ByCS-Drive anmelden und Sync-Passwort festlegen: schützt deine Daten"
        case 2: return "ByCS-Drive: mit der Anmeldung aus Schritt 1 schon erledigt"
        #else
        case 0: return "Sync-Passwort festlegen: schützt deine Daten"
        case 2: return "Im ByCS-Drive anmelden: für Klassen und Schülerheft"
        #endif
        case 1: return "Gerät sichern: Code und Face ID bzw. Touch ID"
        case 3: return "Dienstmail anmelden"
        case 4: return "Deine Klasse anlegen (geht nur mit ByCS-Anmeldung)"
        case 5: return "Deinen Stundenplan eintragen"
        default: return "Extras: Schullogo und Kalender (freiwillig)"
        }
    }

    // MARK: Datenschutz

    private var datenschutz: some View {
        Group {
            Text("Lehrerpult enthält Daten von Schülerinnen und Schülern. Bitte einmal kurz lesen:")
                .font(.title3)

            InfoKarte(symbol: "lock.shield", farbe: Palette.gruen, titel: "Das macht die App für dich") {
                Haken("Alles wird verschlüsselt (AES-256), bevor es ins ByCS-Drive geht. Auch auf dem Gerät.")
                Haken("Die App sperrt sich selbst. Öffnen nur mit Face ID, Touch ID oder Code.")
                Haken("Kein Werbe-Tracking, kein Konto beim Entwickler, kein fremder Server.")
                Haken("Ins Schülerheft gehen nur Hausaufgaben, Proben und Stundenplan, nie Noten oder Namen.")
            }

            InfoKarte(symbol: "hand.raised", farbe: Palette.terrakotta, titel: "Darauf achtest du") {
                Punkt("Dein Sync-Passwort gut merken oder sicher aufschreiben. Ohne es kommt niemand an die Daten, auch du nicht.")
                Punkt("Gerät nicht entsperrt liegen lassen.")
                Punkt("Nur eintragen, was du für Unterricht und Erziehung wirklich brauchst.")
                Punkt("Ausgedruckte oder exportierte Listen nicht offen herumliegen lassen.")
            }

            Button { impressum = true } label: {
                Label("Ausführliche Datenschutzhinweise lesen", systemImage: "info.circle")
            }
            .buttonStyle(.borderless)

            Toggle(isOn: $gelesen) {
                Text("Gelesen und verstanden").font(.title3.weight(.semibold))
            }
            #if os(macOS)
            .toggleStyle(.checkbox)
            #endif
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(gelesen ? Palette.salbei.opacity(0.18) : Palette.kachel))
        }
    }

    // MARK: Schritt 1 – Sync-Passwort (Ordner + Passwort)

    private var syncSchritt: some View {
        Group {
            #if os(macOS)
            Text("Deine Daten werden mit einem Passwort verschlüsselt und in deinem ByCS-Drive gespeichert. Dazu wählst du einmal den Ordner und legst das Passwort fest.")
                .font(.title3)
            #else
            Text("Deine Daten werden mit einem Passwort verschlüsselt und in deinem ByCS-Drive gespeichert. Dazu meldest du dich einmal an und legst das Passwort fest.")
                .font(.title3)
            #endif

            // ① Mac: Ordner, iPad: Anmeldung im ByCS-Drive
            VStack(alignment: .leading, spacing: 12) {
                #if os(macOS)
                TeilTitel(nummer: "①", titel: "Ordner „SchulApp“ wählen", fertig: ordnerOK)
                NummerPunkt(1, "Auf „Ordner wählen“ klicken.")
                NummerPunkt(2, "Links „bycsdrive“ → „Persönlich“ → „SchulApp“ anklicken.")
                NummerPunkt(3, "Unten rechts auf „Öffnen“ klicken.")

                Button { typen = [.folder]; waehlen = true } label: {
                    Label(ordner.map { SyncStore.istDatei($0) ? "Anderen Ordner wählen …" : "Gewählt: \($0.lastPathComponent)" }
                          ?? "Ordner wählen …", systemImage: "folder")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(ordnerOK ? Palette.salbei : Palette.blau)
                .controlSize(.large)

                if pruefe { ProgressView("Wird geprüft …") }
                else if let ordner, SyncStore.istDatei(ordner) {
                    Label(vorhanden ? "Sync-Datei gefunden. Du verbindest ein weiteres Gerät."
                                    : "Diese Datei lässt sich nicht lesen. Bitte die Datei „SchulApp.sync“ wählen.",
                          systemImage: vorhanden ? "checkmark.circle.fill" : "exclamationmark.triangle")
                        .foregroundStyle(vorhanden ? Palette.salbei : Palette.terrakotta)
                } else if ordner != nil {
                    Label(vorhanden ? "Hier liegen schon Daten. Du verbindest ein weiteres Gerät, die App übernimmt sie."
                                    : "Alles richtig. Hier legt die App deine Daten neu an.",
                          systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Palette.salbei)
                }
                #else
                driveTeil
                #endif
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))

            // ② Passwort
            VStack(alignment: .leading, spacing: 12) {
                TeilTitel(nummer: "②", titel: vorhanden ? "Sync-Passwort eingeben" : "Sync-Passwort festlegen", fertig: ordnerOK && passwortOK)
                Text(vorhanden
                     ? "Dasselbe Passwort wie auf deinem ersten Gerät."
                     : "Mindestens \(Self.mindestlaenge) Zeichen. Tipp: drei Wörter und eine Zahl, z. B. „Tafel Kreide Pause 7“. Nicht dein ByCS-Passwort!")
                    .font(.callout).foregroundStyle(.secondary)
                SecureField(vorhanden ? "Sync-Passwort" : "Neues Sync-Passwort", text: $passwort)
                    #if os(iOS)
                    .textContentType(vorhanden ? .password : .newPassword)
                    #endif
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.large)
                if !vorhanden {
                    SecureField("Noch einmal eingeben", text: $wiederholung)
                        #if os(iOS)
                        .textContentType(.newPassword)
                        #endif
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.large)
                    if !passwort.isEmpty && passwort.count < Self.mindestlaenge {
                        Text("Noch \(Self.mindestlaenge - passwort.count) Zeichen.").font(.footnote).foregroundStyle(.secondary)
                    } else if !wiederholung.isEmpty && passwort != wiederholung {
                        Text("Die beiden Eingaben sind nicht gleich.").font(.footnote).foregroundStyle(Palette.terrakotta)
                    } else if passwortOK {
                        Label("Passt. Schreib es dir jetzt sicher auf.", systemImage: "checkmark.circle.fill")
                            .font(.footnote).foregroundStyle(Palette.salbei)
                    }
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))
            .disabled(!ordnerOK)
            .opacity(ordnerOK ? 1 : 0.5)
        }
    }

    #if os(iOS)
    /// Teil ① am iPad: Anmeldung im ByCS-Drive statt Ordnerwahl. In der Dateien-App ist ByCS-Drive für andere
    /// Apps ausgegraut, deshalb spricht die App direkt mit dem Server und legt den Ordner selbst an.
    private var driveTeil: some View {
        VStack(alignment: .leading, spacing: 12) {
            TeilTitel(nummer: "①", titel: "Im ByCS-Drive anmelden", fertig: ordnerOK)
            NummerPunkt(1, "Auf „Im ByCS-Drive anmelden“ tippen.")
            NummerPunkt(2, "Mit deinem ByCS-Benutzernamen und Passwort anmelden.")
            NummerPunkt(3, "Fertig. Den Ordner „SchulApp“ legt die App selbst an.")

            Button {
                Task {
                    if await DriveBrowser.shared.token() != nil { await driveSuchen() } else { driveOffen = true }
                }
            } label: {
                Label(serverGewaehlt ? "Angemeldet" : "Im ByCS-Drive anmelden",
                      systemImage: serverGewaehlt ? "checkmark.circle.fill" : "person.badge.key")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).tint(serverGewaehlt ? Palette.salbei : Palette.blau)
            .controlSize(.large)
            .disabled(pruefe)

            if pruefe { ProgressView("Wird geprüft …") }
            else if let ordner {
                if SyncStore.istDatei(ordner) && !vorhanden {
                    Label("Diese Datei lässt sich nicht lesen. Bitte die Datei „SchulApp.sync“ wählen.",
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Palette.terrakotta)
                } else {
                    Label(vorhanden ? "Hier liegen schon Daten. Du verbindest ein weiteres Gerät, die App übernimmt sie."
                                    : "Alles richtig. Die App legt deine Daten neu an.",
                          systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Palette.salbei)
                }
            }

            if serverGewaehlt && funde.count > 1 {
                Text("Es gibt mehrere Sync-Dateien. Wähle die, die du am anderen Gerät benutzt:")
                    .font(.callout).foregroundStyle(.secondary)
                ForEach(funde) { f in
                    let gewaehlt = ordner == SyncStore.serverOrt(f.ordner)
                    Button { ordner = SyncStore.serverOrt(f.ordner) } label: {
                        HStack {
                            Image(systemName: gewaehlt ? "largecircle.fill.circle" : "circle")
                            VStack(alignment: .leading) {
                                Text(f.ordner)
                                if let d = f.geaendert {
                                    Text("Geändert \(d, format: .dateTime.day().month().hour().minute())")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
                    .accessibilityAddTraits(gewaehlt ? .isSelected : [])
                }
            }

            DisclosureGroup("Schon am Mac eingerichtet, aber es werden keine Daten gefunden?") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Dann liegt dein Ordner an einer anderen Stelle. Wähle direkt die Datei „SchulApp.sync“ (dafür brauchst du die App „ByCS Drive“ auf diesem iPad):")
                        .font(.callout).foregroundStyle(.secondary)
                    Button { typen = [.data]; waehlen = true } label: {
                        Label("Datei „SchulApp.sync“ wählen …", systemImage: "doc.badge.ellipsis")
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.top, 6)
            }
            .font(.callout)
        }
        .sheet(isPresented: $driveOffen) { driveAnmeldung }
        .task {
            // Schon angemeldet (z. B. beim Wechsel des Speicherorts)? Dann ohne Tippen weiter.
            DriveBrowser.shared.ladeStart()
            for _ in 0..<8 where ordner == nil && !driveOffen && !pruefe {
                if await DriveBrowser.shared.token() != nil { await driveSuchen(); return }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
            }
        }
    }

    private var serverGewaehlt: Bool { ordner.map(SyncStore.istServer) ?? false }

    /// Anmeldeseite von ByCS-Drive; schließt sich von selbst, sobald die Anmeldung steht.
    private var driveAnmeldung: some View {
        NavigationStack {
            DriveWebView(browser: .shared)
                .navigationTitle("Im ByCS-Drive anmelden")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { driveOffen = false } }
                    ToolbarItem(placement: .primaryAction) {
                        Button { DriveBrowser.shared.heim() } label: { Label("Neu laden", systemImage: "arrow.clockwise") }
                    }
                }
        }
        .task {
            DriveBrowser.shared.ladeStart()
            while !Task.isCancelled {
                if await DriveBrowser.shared.token() != nil {
                    driveOffen = false
                    // Eigene Aufgabe: Die des Blatts endet mit dem Schließen.
                    Task { await driveSuchen() }
                    return
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    /// Nach der Anmeldung: Gibt es schon eine Sync-Datei (weiteres Gerät), oder wird neu angelegt?
    private func driveSuchen() async {
        guard !pruefe else { return }
        pruefe = true
        fehler = nil
        defer { pruefe = false }
        do {
            funde = try await SyncStore.aufServerSuchen()
            ordner = SyncStore.serverOrt(funde.first?.ordner ?? SyncStore.serverOrdner)
            vorhanden = !funde.isEmpty
        } catch DriveFehler.nichtAngemeldet {
            // Anmeldung abgelaufen: Seite neu laden, damit sie wieder nach den Zugangsdaten fragt.
            ordner = nil
            vorhanden = false
            DriveBrowser.shared.heim()
            fehler = "Deine Anmeldung im ByCS-Drive ist abgelaufen. Bitte melde dich noch einmal an."
        } catch {
            ordner = nil
            vorhanden = false
            fehler = "ByCS-Drive ist gerade nicht erreichbar: \(error.localizedDescription)"
        }
    }
    #endif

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
            schritt = .sync
        }
    }

    // MARK: Schritt 2 – Gerät sichern

    private var geraetSchritt: some View {
        Group {
            #if os(iOS)
            Text("Damit niemand an die Schülerdaten kommt, öffnet sich Lehrerpult nur mit Gerätecode und Face ID.")
                .font(.title3)
            InfoKarte(symbol: "faceid", farbe: Palette.petrol, titel: "Schon eingerichtet? Dann einfach „Prüfen“ tippen.") {
                Text("Sonst so:").font(.callout).foregroundStyle(.secondary)
                NummerPunkt(1, "iPad-Einstellungen öffnen → „Face ID & Code“.")
                NummerPunkt(2, "„Code aktivieren“ (6 Ziffern) und Face ID einrichten.")
                NummerPunkt(3, "Zurück zu Lehrerpult und „Prüfen“ tippen.")
            }
            #else
            Text("Damit niemand an die Schülerdaten kommt, öffnet sich Lehrerpult nur mit Touch ID oder deinem Mac-Passwort.")
                .font(.title3)
            InfoKarte(symbol: "touchid", farbe: Palette.petrol, titel: "Schon eingerichtet? Dann einfach „Prüfen“ klicken.") {
                Text("Sonst so:").font(.callout).foregroundStyle(.secondary)
                NummerPunkt(1, "Systemeinstellungen → „Touch ID & Passwort“.")
                NummerPunkt(2, "Anmeldepasswort festlegen und Touch ID einrichten.")
                NummerPunkt(3, "Zurück zu Lehrerpult und „Prüfen“ klicken.")
            }
            #endif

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
                    Label(geraetOK ? "Geprüft, alles in Ordnung" : "Prüfen", systemImage: geraetOK ? "checkmark.circle.fill" : "lock.shield")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(geraetOK ? Palette.salbei : Palette.petrol)
            .controlSize(.large)
            .disabled(geraetPruefe || geraetOK)

            if geraetOK {
                Label("Jetzt unten auf „Fertig, weiter“ tippen. Danach geht es Schritt für Schritt weiter.", systemImage: "hand.point.down")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if let m = geraetMeldung {
                Label(m, systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(Palette.terrakotta)
            }
        }
    }
}

/// Überschrift eines Teils innerhalb eines Schritts (① ②) mit Haken, wenn erledigt.
struct TeilTitel: View {
    let nummer: String
    let titel: String
    var fertig = false
    var body: some View {
        HStack(spacing: 8) {
            Text(nummer).font(.title2.weight(.semibold)).foregroundStyle(fertig ? Palette.salbei : Palette.petrol)
            Text(titel).font(.headline)
            Spacer()
            if fertig {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.salbei).font(.title3)
                    .accessibilityLabel("erledigt")
            }
        }
    }
}

/// Fahrplan oben: nummerierte Kreise mit kurzem Titel, erledigte mit Haken, der aktuelle gefüllt.
struct FahrplanLeiste: View {
    let schritte: [String]
    /// Index des aktuellen Schritts (-1: noch keiner, schritte.count: alle fertig).
    let aktuell: Int
    let erledigt: Set<Int>

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            ForEach(Array(schritte.enumerated()), id: \.offset) { i, titel in
                VStack(spacing: 4) {
                    ZStack {
                        Circle()
                            .fill(i == aktuell ? Palette.petrol
                                  : (erledigt.contains(i) ? Palette.salbei : Color.secondary.opacity(0.18)))
                            .frame(width: 28, height: 28)
                        if erledigt.contains(i) && i != aktuell {
                            Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        } else {
                            Text("\(i + 1)").font(.system(size: 13, weight: .bold))
                                .foregroundStyle(i == aktuell ? Color.white : Color.secondary)
                        }
                    }
                    Text(titel)
                        .font(.caption2.weight(i == aktuell ? .bold : .regular))
                        .foregroundStyle(i == aktuell ? Color.primary : Color.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(aktuell >= 0 && aktuell < schritte.count
                            ? "Schritt \(aktuell + 1) von \(schritte.count): \(schritte[aktuell])"
                            : "\(erledigt.count) von \(schritte.count) Schritten erledigt")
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

/// Nummerierter Arbeitsschritt (1., 2., 3.) in einer Anleitung.
struct NummerPunkt: View {
    let nummer: Int
    let text: String
    init(_ nummer: Int, _ text: String) { self.nummer = nummer; self.text = text }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(nummer).").font(.callout.weight(.bold)).foregroundStyle(Palette.petrol)
                .frame(minWidth: 18, alignment: .trailing)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout)
    }
}

/// Punkt mit grünem Haken (Checkliste).
struct Haken: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "checkmark.circle").foregroundStyle(Palette.salbei)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout)
    }
}
