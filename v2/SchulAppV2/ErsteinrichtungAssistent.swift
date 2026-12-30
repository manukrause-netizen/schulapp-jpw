import SwiftUI

// Geführte Ersteinrichtung nach Sync-Passwort und Gerätesperre (Wunsch Manu 18.12.2026, Reihenfolge 19.12.2026).
// Erstes Gerät: 3 ByCS-Drive → 4 Dienstmail → 5 Klasse → 6 Stundenplan → 7 Extras (Schule, Kalender) → Fertig.
// Ohne ByCS-Anmeldung lässt sich keine Klasse aus ByCS anlegen, deshalb kommt ByCS-Drive zuerst.
// Weiteres Gerät (Sync-Datei war schon da): nur die Schritte, die je Gerät gelten (ByCS-Drive, Dienstmail).
// Jede Seite: wofür, nummerierte Anleitung, ein großer Knopf, Haken wenn erledigt. Später: Einstellungen → Ersteinrichtung.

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
        case drive, mail, klassen, stundenplan, extras, fertig
        var id: String { rawValue }

        var titel: String {
            switch self {
            case .drive: return "Im ByCS-Drive anmelden"
            case .mail: return "Dienstmail anmelden"
            case .klassen: return "Deine Klasse anlegen"
            case .stundenplan: return "Deinen Stundenplan eintragen"
            case .extras: return "Extras (freiwillig)"
            case .fertig: return "Fertig"
            }
        }
        /// Kurzer Titel im Fahrplan.
        var kurz: String {
            switch self {
            case .drive: return "ByCS-Drive"
            case .mail: return "Dienstmail"
            case .klassen: return "Klasse"
            case .stundenplan: return "Stundenplan"
            case .extras: return "Extras"
            case .fertig: return "Fertig"
            }
        }
        var symbol: String {
            switch self {
            case .drive: return "externaldrive"
            case .mail: return "envelope"
            case .klassen: return "person.3"
            case .stundenplan: return "tablecells"
            case .extras: return "sparkles"
            case .fertig: return "checkmark.seal"
            }
        }
        var farbe: Color {
            switch self {
            case .drive: return Palette.blau
            case .mail: return Palette.himmel
            case .klassen: return Palette.salbei
            case .stundenplan: return Palette.ocker
            case .extras: return Palette.flieder
            case .fertig: return Palette.gruen
            }
        }
        /// Freiwillig: „Weiter“ ist immer der Hauptknopf.
        var freiwillig: Bool { self == .extras }
        /// Gilt nur auf diesem Gerät (muss auf jedem Gerät einmal gemacht werden).
        var jeGeraet: Bool { self == .drive || self == .mail }
    }

    /// Blätter, die aus einem Schritt heraus geöffnet werden.
    enum Blatt: String, Identifiable {
        case drive, mail, klassenListe, stundenplan, schule, kalender
        var id: String { rawValue }
    }

    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @ObservedObject private var mail = MailBrowser.shared
    @ObservedObject private var byCS = KlassenByCS.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(ErsteinrichtungAssistent.modusKey) private var modus = "neu"
    @State private var schritt: Schritt?
    @State private var offen: Blatt?
    @State private var neueKlasse: Klasse?
    @State private var klasseAusByCS = false
    @State private var driveAngemeldet = false
    @State private var gestartet = false

    private var schritte: [Schritt] {
        modus == "geraet" ? [.drive, .mail, .fertig] : Schritt.allCases
    }
    private var aktuell: Schritt { schritt ?? schritte[0] }
    private var index: Int { schritte.firstIndex(of: aktuell) ?? 0 }
    private var ohneFertig: [Schritt] { schritte.filter { $0 != .fertig } }

    /// Ist der Schritt schon erledigt (soweit die App das erkennen kann)?
    private func erledigt(_ s: Schritt) -> Bool {
        switch s {
        case .drive: return driveAngemeldet || !byCS.lehrerSpaces.isEmpty
        case .mail: return mail.zustand == .angemeldet || mail.gespeicherteAnmeldung
        case .klassen: return !store.klassen.isEmpty
        case .stundenplan: return !store.doc.planStunden.aktiv.isEmpty
        case .extras: return schuleEingetragen || !store.doc.einstellungen.aktiveAbos.isEmpty
        case .fertig: return true
        }
    }

    private var schuleEingetragen: Bool {
        !store.zeugnisVorgaben.schule.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                kopf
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
            .navigationTitle("Einrichtung")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Später weitermachen") { schliessen() }
                        .help("Die Einrichtung findest du jederzeit unter Einstellungen ganz oben.")
                }
            }
        }
        .sheet(item: $offen) { b in
            blatt(b)
                .environmentObject(store)
                .environmentObject(abo)
                #if os(macOS)
                .frame(minWidth: 820, minHeight: 620)
                #endif
        }
        .sheet(item: $neueKlasse) { k in
            KlasseBearbeitenView(klasse: k, byCSStart: klasseAusByCS) { store.speichere($0, in: \.klassen) }
                .environmentObject(store)
                .environmentObject(abo)
        }
        .onChange(of: offen) { _, neu in
            if neu == nil { Task { await drivePruefen() } }
        }
        .task {
            await drivePruefen()
            // Beim Öffnen (auch „Einrichtung fortsetzen“) beim ersten offenen Schritt beginnen.
            if !gestartet {
                gestartet = true
                schritt = ohneFertig.first { !erledigt($0) && !$0.freiwillig } ?? schritte[0]
            }
        }
        #if os(macOS)
        .frame(minWidth: 620, minHeight: 640)
        #endif
    }

    private func drivePruefen() async {
        driveAngemeldet = await DriveBrowser.shared.token() != nil
    }

    // MARK: Kopf, Fuß

    /// Fahrplan über die ganze Einrichtung: Sync-Passwort und Gerät sichern sind schon erledigt.
    private var kopf: some View {
        let vorher = ["Sync-Passwort", "Gerät sichern"]
        let titel = vorher + ohneFertig.map(\.kurz)
        var fertigSet = Set([0, 1])
        for (i, s) in ohneFertig.enumerated() where erledigt(s) && !s.freiwillig { fertigSet.insert(i + 2) }
        let pos = aktuell == .fertig ? titel.count : index + 2
        return VStack(alignment: .leading, spacing: 10) {
            Text(aktuell == .fertig ? "Geschafft" : "Schritt \(pos + 1) von \(titel.count)")
                .font(.subheadline).foregroundStyle(.secondary)
            FahrplanLeiste(schritte: titel, aktuell: pos, erledigt: fertigSet)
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
                Button { schliessen() } label: { Text("Lehrerpult starten").frame(minWidth: 160) }
                    .buttonStyle(.borderedProminent).tint(Palette.petrol)
                    .keyboardShortcut(.defaultAction)
            } else if erledigt(aktuell) || aktuell.freiwillig {
                Button { schritt = schritte[index + 1] } label: {
                    HStack(spacing: 8) { Text("Weiter"); Image(systemName: "chevron.right") }
                        .frame(minWidth: 160)
                }
                .buttonStyle(.borderedProminent).tint(Palette.petrol)
                .keyboardShortcut(.defaultAction)
            } else {
                // Noch nicht erledigt: Der große Knopf im Schritt ist die Hauptsache, Überspringen nur klein.
                Button { schritt = schritte[index + 1] } label: {
                    Text("Überspringen, später machen").frame(minWidth: 160)
                }
                .buttonStyle(.bordered)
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

        switch s {
        case .drive: driveSchritt
        case .mail: mailSchritt
        case .klassen: klassenSchritt
        case .stundenplan: stundenplanSchritt
        case .extras: extrasSchritt
        case .fertig: EmptyView()
        }

        if !s.freiwillig {
            statusZeile(s)
        }
    }

    private func statusZeile(_ s: Schritt) -> some View {
        Label(erledigt(s) ? status(s) : "Noch nicht erledigt.",
              systemImage: erledigt(s) ? "checkmark.circle.fill" : "circle.dashed")
            .foregroundStyle(erledigt(s) ? Palette.salbei : .secondary)
            .font(erledigt(s) ? Font.title3.weight(.semibold) : Font.callout)
            .padding(.top, 4)
    }

    private func status(_ s: Schritt) -> String {
        switch s {
        case .drive: return "Erledigt: Du bist im ByCS-Drive angemeldet."
        case .mail: return "Erledigt: Dienstmail ist angemeldet."
        case .klassen:
            let n = store.klassen.count
            return n == 1 ? "Erledigt: 1 Klasse angelegt." : "Erledigt: \(n) Klassen angelegt."
        case .stundenplan:
            let n = store.doc.planStunden.aktiv.count
            return n == 1 ? "Erledigt: 1 Stunde im Stundenplan." : "Erledigt: \(n) Stunden im Stundenplan."
        case .extras, .fertig: return ""
        }
    }

    /// Großer Hauptknopf eines Schritts.
    private func hauptKnopf(_ titel: String, _ symbol: String, _ farbe: Color, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            Label(titel, systemImage: symbol).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent).tint(farbe)
        .controlSize(.large)
    }

    // 3 – ByCS-Drive
    private var driveSchritt: some View {
        Group {
            Text("Damit die App deine Klassen in ByCS findet und Hausaufgaben ins Schülerheft schicken kann.")
                .font(.title3)
            InfoKarte(symbol: "list.number", farbe: Palette.blau, titel: "So geht’s") {
                NummerPunkt(1, "Unten auf „ByCS-Drive öffnen“ tippen.")
                NummerPunkt(2, "Mit deinem ByCS-Benutzernamen und Passwort anmelden.")
                NummerPunkt(3, "Siehst du deine Ordner? Dann oben rechts auf „Fertig“.")
            }
            if !erledigt(.drive) {
                hauptKnopf("ByCS-Drive öffnen", "externaldrive", Palette.blau) { offen = .drive }
            } else {
                Button("Noch einmal öffnen") { offen = .drive }.buttonStyle(.borderless)
            }
        }
    }

    // 4 – Dienstmail
    private var mailSchritt: some View {
        Group {
            Text("Dann siehst du neue Dienstmails direkt in der App, z. B. auf der Startseite.")
                .font(.title3)
            InfoKarte(symbol: "list.number", farbe: Palette.himmel, titel: "So geht’s") {
                NummerPunkt(1, "Unten auf „Dienstmail öffnen“ tippen.")
                NummerPunkt(2, "Mit deiner Dienstmail-Adresse und deinem Passwort anmelden.")
                NummerPunkt(3, "Siehst du deinen Posteingang? Dann oben rechts auf „Fertig“.")
            }
            Text("Die Anmeldung bleibt nur auf diesem Gerät gespeichert. Keine Dienstmail in der App? Einfach überspringen.")
                .font(.callout).foregroundStyle(.secondary)
            if !erledigt(.mail) {
                hauptKnopf("Dienstmail öffnen", "envelope", Palette.himmel) { offen = .mail }
            } else {
                Button("Noch einmal öffnen") { offen = .mail }.buttonStyle(.borderless)
            }
        }
    }

    // 5 – Klasse
    private var klassenSchritt: some View {
        Group {
            Text("Deine Klasse mit allen Schülernamen. Sie wird in allen Modulen verwendet.")
                .font(.title3)

            if !erledigt(.drive) {
                InfoKarte(symbol: "exclamationmark.triangle", farbe: Palette.terrakotta, titel: "Erst im ByCS-Drive anmelden") {
                    Text("Ohne ByCS-Anmeldung findet die App deine Klasse nicht. Geh bitte einen Schritt zurück.")
                        .font(.callout)
                    Button { schritt = .drive } label: {
                        Label("Zurück zu „ByCS-Drive“", systemImage: "arrow.uturn.left")
                    }
                    .buttonStyle(.bordered)
                }
            }

            InfoKarte(symbol: "list.number", farbe: Palette.salbei, titel: "So geht’s") {
                NummerPunkt(1, "Auf „Klasse aus ByCS übernehmen“ tippen.")
                NummerPunkt(2, "Klasse suchen, z. B. „7a“, und antippen.")
                NummerPunkt(3, "Lehrkräfte abwählen und übernehmen.")
                NummerPunkt(4, "Bist du Klassenleitung? Schalter „Ich bin Klassenleitung“ an.")
                NummerPunkt(5, "Oben rechts auf „Fertig“. Für jede weitere Klasse wiederholen.")
            }

            hauptKnopf(store.klassen.isEmpty ? "Klasse aus ByCS übernehmen" : "Weitere Klasse aus ByCS übernehmen",
                       "person.3.sequence", Palette.salbei) {
                klasseAusByCS = true
                neueKlasse = Klasse(name: "")
            }
            .disabled(!erledigt(.drive))

            VStack(alignment: .leading, spacing: 10) {
                Text("Du bist Fachlehrkraft und eine Klassenleitung hat dich eingeladen?").font(.callout)
                Button {
                    Task { await byCS.abgleichen(store) }
                } label: {
                    HStack {
                        Label("Eingeladene Klassen holen", systemImage: "arrow.down.circle")
                        if byCS.laeuft { ProgressView().controlSize(.small) }
                    }
                }
                .buttonStyle(.bordered)
                .disabled(!erledigt(.drive) || byCS.laeuft)
                if let m = byCS.meldung { Text(m).font(.footnote).foregroundStyle(.secondary) }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))

            if !store.klassen.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Deine Klassen").font(.headline)
                    ForEach(store.klassen) { k in
                        Label("\(k.name) · \(k.schueler?.count ?? 0) Schüler", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Palette.salbei)
                    }
                    Button("Klassen bearbeiten …") { offen = .klassenListe }.buttonStyle(.borderless)
                }
            }

            Button("Ohne ByCS: Klasse von Hand anlegen …") {
                klasseAusByCS = false
                neueKlasse = Klasse(name: "")
            }
            .buttonStyle(.borderless)
            .font(.callout)
        }
    }

    // 6 – Stundenplan
    private var stundenplanSchritt: some View {
        Group {
            Text("Dein Stundenplan für jede Woche. Daraus entstehen „Heute“, die Wochenansicht und das Schülerheft.")
                .font(.title3)

            if store.klassen.isEmpty {
                InfoKarte(symbol: "exclamationmark.triangle", farbe: Palette.terrakotta, titel: "Erst eine Klasse anlegen") {
                    Text("Im Stundenplan wählst du deine Klassen aus. Lege deshalb zuerst eine Klasse an.")
                        .font(.callout)
                    Button { schritt = .klassen } label: {
                        Label("Zurück zu „Klasse“", systemImage: "arrow.uturn.left")
                    }
                    .buttonStyle(.bordered)
                }
            }

            InfoKarte(symbol: "list.number", farbe: Palette.ocker, titel: "So geht’s") {
                NummerPunkt(1, "Auf „Stundenplan öffnen“ tippen.")
                NummerPunkt(2, "In ein leeres Feld tippen, Klasse und Fach wählen.")
                NummerPunkt(3, "In eine Pause tippen, wenn du dort Aufsicht hast.")
                NummerPunkt(4, "Oben rechts auf „Fertig“.")
            }
            Text("Andere Stundenzeiten? Im Stundenplan „Stunden und Pausen anpassen …“. Einzelne Änderungen machst du später in der Wochenansicht.")
                .font(.callout).foregroundStyle(.secondary)

            hauptKnopf("Stundenplan öffnen", "tablecells", Palette.ocker) { offen = .stundenplan }
                .disabled(store.klassen.isEmpty)
        }
    }

    // 7 – Extras
    private var extrasSchritt: some View {
        Group {
            Text("Beides ist freiwillig. Du kannst es auch später unter Einstellungen machen.")
                .font(.title3)

            extraKarte(titel: "Schule und Schullogo", text: "Steht oben auf Zeugnis, Notenlisten und anderen Ausdrucken.",
                       symbol: "building.columns", farbe: Palette.graublau, fertig: schuleEingetragen,
                       knopf: "Schule eintragen") { offen = .schule }

            extraKarte(titel: "Kalender aus dem Schulmanager", text: "Termine und Klassenarbeiten erscheinen dann in der App. Im Schulmanager: Kalender → „Abonnieren“ → ganze Seite kopieren → hier einfügen.",
                       symbol: "calendar", farbe: Palette.terrakotta, fertig: !store.doc.einstellungen.aktiveAbos.isEmpty,
                       knopf: "Kalender einfügen") { offen = .kalender }
        }
    }

    private func extraKarte(titel: String, text: String, symbol: String, farbe: Color, fertig: Bool,
                            knopf: String, aktion: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .foregroundStyle(Palette.symbolWeiss)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(farbe))
                Text(titel).font(.headline)
                Spacer()
                if fertig { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.salbei).font(.title3) }
            }
            Text(text).font(.callout).foregroundStyle(.secondary)
            Button(fertig ? "Ändern …" : knopf, action: aktion)
                .buttonStyle(.bordered).tint(farbe).controlSize(.large)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))
    }

    // MARK: Fertig

    private var fertig: some View {
        Group {
            HStack(spacing: 14) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 44)).foregroundStyle(Palette.gruen)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Geschafft!").font(.title.bold())
                    Text(modus == "geraet"
                         ? "Klassen, Stundenplan und Termine kommen aus deiner Sync-Datei."
                         : "Lehrerpult ist eingerichtet.")
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                ForEach(ohneFertig) { s in
                    Button { schritt = s } label: {
                        HStack(spacing: 12) {
                            Image(systemName: erledigt(s) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(erledigt(s) ? Palette.salbei : .secondary)
                                .font(.title3)
                            Text(s.titel).foregroundStyle(.primary)
                            Spacer()
                            if !erledigt(s) { Text(s.freiwillig ? "freiwillig" : "noch offen").font(.callout).foregroundStyle(.secondary) }
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 12).padding(.horizontal, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if s != ohneFertig.last { Divider().padding(.leading, 48) }
                }
            }
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))

            InfoKarte(symbol: "lightbulb", farbe: Palette.ocker, titel: "Gut zu wissen") {
                if modus != "geraet" {
                    Punkt("Zweites Gerät (iPad oder Mac): Lehrerpult dort starten und dasselbe Sync-Passwort eingeben. Am iPad meldest du dich vorher im ByCS-Drive an, am Mac wählst du den Ordner „SchulApp“.")
                }
                Punkt("Alles Offene findest du unter Einstellungen ganz oben bei „Einrichtung fortsetzen“.")
            }
        }
    }

    // MARK: Blätter

    @ViewBuilder private func blatt(_ b: Blatt) -> some View {
        switch b {
        case .stundenplan: StundenplanVorlageView()
        case .kalender: KalenderAboView()
        case .schule: imBlatt { SchulEinstellungenView() }
        case .klassenListe: imBlatt { KlassenView() }
        case .drive: imBlatt { DriveView() }
        case .mail: imBlatt { MailView() }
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

/// Oben in den Einstellungen: Wie weit ist die Einrichtung? Mit Knopf zum Fortsetzen.
struct EinrichtungStatusKarte: View {
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var mail = MailBrowser.shared
    @ObservedObject private var byCS = KlassenByCS.shared
    @State private var driveAngemeldet = false

    private var punkte: [(String, Bool)] {
        [("ByCS-Drive", driveAngemeldet || !byCS.lehrerSpaces.isEmpty),
         ("Dienstmail", mail.zustand == .angemeldet || mail.gespeicherteAnmeldung),
         ("Klasse", !store.klassen.isEmpty),
         ("Stundenplan", !store.doc.planStunden.aktiv.isEmpty)]
    }

    var body: some View {
        let fertig = punkte.filter { $0.1 }.count
        let alles = fertig == punkte.count
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: alles ? "checkmark.seal.fill" : "list.bullet.clipboard")
                    .font(.system(size: 26))
                    .foregroundStyle(alles ? Palette.salbei : Palette.petrol)
                VStack(alignment: .leading, spacing: 2) {
                    Text(alles ? "Alles eingerichtet" : "Einrichtung: \(fertig) von \(punkte.count) erledigt")
                        .font(.headline)
                    Text(alles ? "Sync-Passwort, Gerätesperre, ByCS-Drive, Dienstmail, Klasse und Stundenplan sind fertig."
                               : "Noch offen: " + punkte.filter { !$0.1 }.map { $0.0 }.joined(separator: ", "))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if !alles {
                Button {
                    ErsteinrichtungAssistent.starten(erstesGeraet: true)
                } label: {
                    Label("Einrichtung fortsetzen", systemImage: "arrow.right.circle.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(Palette.petrol)
                .controlSize(.large)
            }
        }
        .padding(.vertical, 6)
        .task { driveAngemeldet = await DriveBrowser.shared.token() != nil }
    }
}
