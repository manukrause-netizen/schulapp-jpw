import SwiftUI

// Ersteinrichtung des Schülerhefts (Wunsch Manu 18.12.2026), Gegenstück zur Ersteinrichtung im Lehrerpult
// (v2/SchulAppV2/EinrichtungView.swift). Kindgerecht für die Jahrgangsstufen 5 bis 9:
// Hallo → Deine Daten (Datenschutz, Haken „gelesen“) → Mit ByCS anmelden → Deine Klasse → Startseite → Fertig.
// Erscheint beim ersten Start; wer die App schon benutzt hat, sieht sie nicht. Später: Einstellungen → Einrichtung.

struct EinrichtungView: View {
    /// Einrichtung auf diesem Gerät abgeschlossen.
    static let fertigKey = "schuelerheft.eingerichtet"

    enum Schritt: Int, CaseIterable {
        case hallo, datenschutz, anmelden, klasse, startseite, fertig
        var titel: String {
            switch self {
            case .hallo: return "Hallo!"
            case .datenschutz: return "Deine Daten"
            case .anmelden: return "Mit ByCS anmelden"
            case .klasse: return "Deine Klasse"
            case .startseite: return "Spruch oder Witz?"
            case .fertig: return "So geht’s"
            }
        }
    }

    enum Suche: Equatable { case nichtGestartet, laeuft, gefunden, keinOrdner, fehler(String) }

    /// Wird aufgerufen, wenn die Einrichtung abgeschlossen ist.
    let fertig: () -> Void

    @EnvironmentObject private var heft: Heft
    @EnvironmentObject private var drive: DriveZugang
    @AppStorage(SpruchArt.schluessel) private var spruchArt: SpruchArt = .sport
    @State private var schritt: Schritt = .hallo
    @State private var gelesen = false
    @State private var suche: Suche = .nichtGestartet
    @State private var impressum = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var weiterErlaubt: Bool {
        switch schritt {
        case .datenschutz: return gelesen
        case .anmelden: return drive.zustand != .pruefe
        case .klasse: return suche != .laeuft
        default: return true
        }
    }

    private var weiterText: String {
        switch schritt {
        case .hallo: return "Los geht’s"
        case .anmelden where drive.zustand != .angemeldet: return "Später anmelden"
        case .fertig: return "Zum Schülerheft"
        default: return "Weiter"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            kopf
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch schritt {
                    case .hallo: hallo
                    case .datenschutz: datenschutz
                    case .anmelden: anmelden
                    case .klasse: klasse
                    case .startseite: startseite
                    case .fertig: fertigSchritt
                    }
                }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(.horizontal, 24).padding(.vertical, 20)
                .frame(maxWidth: .infinity)
                .id(schritt)
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                  removal: .opacity))
            }
            fuss
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.3), value: schritt)
        .sheet(isPresented: $impressum) {
            NavigationStack {
                ImpressumView()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { impressum = false } } }
            }
        }
        .onChange(of: drive.zustand) { _, neu in
            // Nach dem Anmelden direkt weiter zur Klasse.
            if neu == .angemeldet && schritt == .anmelden { schritt = .klasse }
        }
    }

    // MARK: Kopf und Fuß

    private var kopf: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                AppSymbol(groesse: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Willkommen im Schülerheft").font(.title2.bold())
                    Text("Schritt \(schritt.rawValue + 1) von \(Schritt.allCases.count): \(schritt.titel)")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            HStack(spacing: 6) {
                ForEach(Schritt.allCases, id: \.self) { s in
                    Capsule()
                        .fill(s.rawValue <= schritt.rawValue ? Palette.blau : Color.secondary.opacity(0.25))
                        .frame(height: 5)
                }
            }
            .accessibilityHidden(true)
        }
        .frame(maxWidth: 640)
        .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }

    private var fuss: some View {
        HStack(spacing: 12) {
            if schritt != .hallo {
                Button { zurueck() } label: {
                    Label("Zurück", systemImage: "chevron.left").frame(minWidth: 90)
                }
                .buttonStyle(.bordered)
            }
            Spacer()
            Button { weiter() } label: {
                HStack(spacing: 8) {
                    Text(weiterText)
                    if schritt != .fertig { Image(systemName: "chevron.right") }
                }
                .frame(minWidth: 140)
            }
            .buttonStyle(.borderedProminent)
            .tint(Palette.blau)
            .disabled(!weiterErlaubt)
        }
        .controlSize(.large)
        .frame(maxWidth: 640)
        .padding(.horizontal, 24).padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    private func zurueck() {
        // Ohne Anmeldung wurde „Deine Klasse“ übersprungen, also auch rückwärts überspringen.
        if schritt == .startseite && drive.zustand != .angemeldet { schritt = .anmelden; return }
        if let s = Schritt(rawValue: schritt.rawValue - 1) { schritt = s }
    }

    private func weiter() {
        switch schritt {
        case .anmelden where drive.zustand != .angemeldet:
            schritt = .startseite
        case .fertig:
            UserDefaults.standard.set(true, forKey: Self.fertigKey)
            fertig()
        default:
            if let s = Schritt(rawValue: schritt.rawValue + 1) { schritt = s }
        }
    }

    // MARK: Schritt 1 – Hallo

    private var hallo: some View {
        Group {
            Text("Das Schülerheft ist dein Hausaufgabenheft auf dem iPad. Hier siehst du, was du aufhast, wann die nächste Probe ist und wie lange es noch bis zu den Ferien dauert.")
                .foregroundStyle(.secondary)

            InfoKarte(symbol: "book.closed", farbe: Palette.blau, titel: "Das kann die App") {
                Punkt("Hausaufgaben: Deine Lehrkräfte tragen sie ein, du hakst sie ab, wenn du fertig bist.")
                Punkt("Proben: Du siehst, wann die nächste Probe ansteht.")
                Punkt("Stundenplan: Wenn deine Klassenleitung ihn eingetragen hat, siehst du deine Stunden.")
                Punkt("To-do-Liste: Hier schreibst du dir alles auf, was du nicht vergessen willst.")
            }

            InfoKarte(symbol: "person.crop.circle", farbe: Palette.petrol, titel: "Das brauchst du") {
                Punkt("Deinen ByCS-Zugang: Benutzername und Passwort, die du von der Schule bekommen hast. Damit meldest du dich auch im Unterricht an.")
                Punkt("Internet (WLAN), damit die App neue Hausaufgaben laden kann. Danach kannst du alles auch ohne Internet ansehen.")
                Punkt("Deine Klassenleitung lädt dich in den Ordner „Hausaufgaben“ deiner Klasse ein. Das macht sie, du musst nichts tun.")
            }

            InfoKarte(symbol: "questionmark.bubble", farbe: Palette.ocker, titel: "Du kommst nicht weiter?") {
                Punkt("Frag deine Klassenleitung oder eine Lehrkraft. Du kannst nichts kaputt machen.")
            }
        }
    }

    // MARK: Schritt 2 – Deine Daten

    private var datenschutz: some View {
        Group {
            Text("Bevor es losgeht, lies bitte kurz, was mit deinen Daten passiert. Du kannst das auch zusammen mit deinen Eltern lesen.")
                .foregroundStyle(.secondary)

            InfoKarte(symbol: "lock.shield", farbe: Palette.gruen, titel: "Was die App von dir weiß") {
                Punkt("Die App braucht deinen Namen nicht und hat kein eigenes Konto.")
                Punkt("Du meldest dich auf der Seite von ByCS an. Dein Passwort tippst du dort ein, die App sieht es nie.")
                Punkt("Die App holt nur die Hausaufgaben, Proben und den Stundenplan deiner Klasse aus dem ByCS-Drive.")
            }

            InfoKarte(symbol: "ipad", farbe: Palette.salbei, titel: "Was nur auf deinem iPad bleibt") {
                Punkt("Deine Häkchen, eigenen Hausaufgaben, eigenen Proben und deine To-do-Liste bleiben nur auf diesem iPad.")
                Punkt("Deine Lehrkräfte sehen nicht, was du abhakst oder selbst einträgst.")
            }

            InfoKarte(symbol: "nosign", farbe: Palette.flieder, titel: "Was die App nicht macht") {
                Punkt("Keine Werbung, keine Spiele, kein Chat.")
                Punkt("Die App beobachtet dich nicht: kein Tracking, kein Standort, keine Kamera, kein Mikrofon.")
                Punkt("Der Entwickler der App bekommt keine Daten von dir.")
            }

            InfoKarte(symbol: "hand.raised", farbe: Palette.terrakotta, titel: "Darauf achtest du") {
                Punkt("Dein ByCS-Passwort ist geheim. Gib es niemandem, auch nicht deinen besten Freunden.")
                Punkt("Sperre dein iPad mit einem Code und lass es nicht offen herumliegen.")
                Punkt("Benutzt du ein fremdes iPad, melde dich danach wieder ab (Einstellungen → Abmelden).")
                Punkt("Steht in der App etwas anderes als im Unterricht gesagt, gilt das, was deine Lehrkraft sagt.")
            }

            Button { impressum = true } label: {
                Label("Impressum & Datenschutz lesen", systemImage: "info.circle")
            }
            .buttonStyle(.borderless)

            Toggle(isOn: $gelesen) {
                Text("Ich habe das gelesen.").font(.body.weight(.medium))
            }
            .tint(Palette.blau)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        }
    }

    // MARK: Schritt 3 – Anmelden

    private var anmelden: some View {
        Group {
            Text("Jetzt meldest du dich mit deinem ByCS-Zugang an, genauso wie im Unterricht. Danach holt die App die Hausaufgaben deiner Klasse.")
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 14) {
                switch drive.zustand {
                case .angemeldet:
                    Label("Du bist angemeldet.", systemImage: "checkmark.circle.fill")
                        .font(.headline).foregroundStyle(Palette.salbei)
                case .pruefe, .unbekannt:
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Ich schaue nach, ob du schon angemeldet bist …").foregroundStyle(.secondary)
                    }
                case .abgemeldet:
                    Button { drive.anmeldungZeigen = true } label: {
                        Label("Mit ByCS anmelden", systemImage: "person.crop.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.blau)
                    .controlSize(.large)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))

            InfoKarte(symbol: "list.number", farbe: Palette.himmel, titel: "So geht’s") {
                Punkt(zeichen: "1.", "Tippe auf „Mit ByCS anmelden“. Es öffnet sich die Seite von ByCS.")
                Punkt(zeichen: "2.", "Gib deinen Benutzernamen und dein Passwort ein und tippe auf „Anmelden“.")
                Punkt(zeichen: "3.", "Das Fenster schließt sich von selbst, wenn es geklappt hat.")
            }

            Text("Du hast deinen Zugang gerade nicht da? Tippe auf „Später anmelden“. Du kannst dich jederzeit in den Einstellungen anmelden.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .task { await drive.pruefen() }
    }

    // MARK: Schritt 4 – Deine Klasse

    private var klasse: some View {
        Group {
            Text("Die App sucht jetzt den Ordner „Hausaufgaben“ deiner Klasse im ByCS-Drive.")
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                switch suche {
                case .nichtGestartet, .laeuft:
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Ich suche deine Klasse …").foregroundStyle(.secondary)
                    }
                case .gefunden:
                    Label(heft.daten.klasse.map { "Klasse \($0) gefunden!" } ?? "Deine Klasse ist gefunden!",
                          systemImage: "checkmark.circle.fill")
                        .font(.headline).foregroundStyle(Palette.salbei)
                    let ha = heft.offeneHA.count
                    let proben = heft.proben.filter { $0.datum >= Tag.start(Date()) }.count
                    Punkt(ha == 1 ? "1 offene Hausaufgabe" : "\(ha) offene Hausaufgaben")
                    Punkt(proben == 1 ? "1 Probe ist schon eingetragen" : "\(proben) Proben sind schon eingetragen")
                    Punkt(heft.stundenplan != nil ? "Dein Stundenplan ist da" : "Noch kein Stundenplan (kommt, sobald ihn deine Klassenleitung einträgt)")
                case .keinOrdner:
                    Label("Deine Klasse ist noch nicht freigeschaltet.", systemImage: "hourglass")
                        .font(.headline).foregroundStyle(Palette.ocker)
                    Text("Frag deine Klassenleitung, ob sie dich in den Ordner „Hausaufgaben“ eurer Klasse eingeladen hat. Du kannst trotzdem schon weitermachen. Sobald du eingeladen bist, kommen die Hausaufgaben von selbst.")
                        .font(.callout)
                    nochmal
                case let .fehler(text):
                    Label("Das hat gerade nicht geklappt.", systemImage: "wifi.exclamationmark")
                        .font(.headline).foregroundStyle(Palette.terrakotta)
                    Text(text).font(.callout)
                    nochmal
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        }
        .task { if suche == .nichtGestartet { await klasseSuchen() } }
    }

    private var nochmal: some View {
        Button { Task { await klasseSuchen() } } label: {
            Label("Noch einmal versuchen", systemImage: "arrow.clockwise")
        }
        .buttonStyle(.bordered)
    }

    private func klasseSuchen() async {
        suche = .laeuft
        // Läuft gerade schon ein Abruf (z. B. nach dem Anmelden), auf ihn warten.
        while drive.laedt { try? await Task.sleep(nanoseconds: 300_000_000) }
        do {
            let e = try await drive.abrufen()
            heft.uebernehmen(e.feeds, klasse: e.klasse)
            suche = .gefunden
        } catch DriveZugang.AbrufFehler.keinSpace {
            suche = .keinOrdner
        } catch DriveZugang.AbrufFehler.nichtAngemeldet {
            schritt = .anmelden
            suche = .nichtGestartet
        } catch {
            suche = .fehler("Prüfe, ob das iPad mit dem Internet verbunden ist, und versuch es noch einmal. (\(error.localizedDescription))")
        }
    }

    // MARK: Schritt 5 – Startseite

    private var startseite: some View {
        Group {
            Text("Auf deiner Startseite steht jeden Tag etwas Neues. Was möchtest du lieber lesen?")
                .foregroundStyle(.secondary)

            ForEach(SpruchArt.allCases) { a in
                Button { spruchArt = a } label: {
                    HStack(spacing: 14) {
                        Image(systemName: a.symbol)
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(Palette.symbolWeiss)
                            .frame(width: 42, height: 42)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Palette.altrosa))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(a.titel).font(.headline)
                            Text(a == .sport ? "Ein Spruch von berühmten Sportlerinnen und Sportlern, der dich anspornt."
                                             : "Ein Witz, damit der Tag gut anfängt.")
                                .font(.callout).foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: spruchArt == a ? "checkmark.circle.fill" : "circle")
                            .font(.title2)
                            .foregroundStyle(spruchArt == a ? Palette.blau : Color.secondary)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(spruchArt == a ? Palette.blau : .clear, lineWidth: 2))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(spruchArt == a ? .isSelected : [])
            }

            Text("Das kannst du später in den Einstellungen ändern.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    // MARK: Schritt 6 – Fertig

    private var fertigSchritt: some View {
        Group {
            Text("Geschafft! Hier noch ein paar Tipps, dann kann es losgehen.")
                .foregroundStyle(.secondary)

            InfoKarte(symbol: "square.grid.2x2", farbe: Palette.blau, titel: "Kacheln antippen") {
                Punkt("Auf der Startseite tippst du eine Kachel an, z. B. „Hausaufgaben“, um alles zu sehen.")
                Punkt("Mit „‹ Übersicht“ oben links kommst du zurück.")
            }

            InfoKarte(symbol: "checkmark.circle", farbe: Palette.salbei, titel: "Abhaken und selbst eintragen") {
                Punkt("Tippe auf den Kreis neben einer Hausaufgabe, wenn du sie erledigt hast.")
                Punkt("Mit „+“ trägst du eigene Hausaufgaben und Proben ein. Ein neues To-do schreibst du oben in die To-do-Liste.")
            }

            InfoKarte(symbol: "arrow.down", farbe: Palette.petrol, titel: "Neu laden") {
                Punkt("Die App lädt neue Hausaufgaben von selbst. Willst du sofort nachsehen, zieh die Seite nach unten.")
            }

            InfoKarte(symbol: "ellipsis.circle", farbe: Palette.graublau, titel: "Einstellungen") {
                Punkt("Der Knopf „…“ oben rechts öffnet die Einstellungen. Dort meldest du dich an oder ab und kannst diese Einführung noch einmal ansehen.")
            }
        }
    }
}

// MARK: - Bausteine

/// Karte mit farbigem Symbol, Titel und Aufzählung (wie im Lehrerpult).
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
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .accessibilityElement(children: .combine)
    }
}

/// Aufzählungspunkt in einer InfoKarte.
struct Punkt: View {
    let text: String
    /// Aufzählungszeichen, für nummerierte Schritte z. B. „1.“.
    var zeichen = "•"
    init(zeichen: String = "•", _ text: String) { self.zeichen = zeichen; self.text = text }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(zeichen).foregroundStyle(.secondary)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.callout)
    }
}
