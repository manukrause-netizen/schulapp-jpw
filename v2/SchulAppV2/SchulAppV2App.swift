import SwiftUI

@main
struct SchulAppV2App: App {
    @StateObject private var store = SyncStore()
    @StateObject private var abo = KalenderAbo()
    @AppStorage(Stil.schluessel) private var stil: Stil = .fokus
    @Environment(\.scenePhase) private var phase

    init() {
        // Datenschutz: App-Sperre gleich beim Start aktiv, alte Exporte löschen, Schlüsselbund nur bei entsperrtem Gerät.
        _ = AppSperre.shared
        ExportOrdner.aufraeumen()
        Keychain.schutzAnheben()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch store.zustand {
                case .startet: ProgressView()
                case .einrichten: EinrichtungView()
                case .bereit: RootView()
                }
            }
            .mitStartBild()
            .mitAppSperre()
            .schriftgroesse()
            .mitStil(stil)
            #if os(macOS)
            // Formulare am Mac wie am iPad: gruppierte Abschnitte mit Zeilen und Pfeilen (Wunsch Manu).
            .formStyle(.grouped)
            #endif
            .environmentObject(store)
            .environmentObject(abo)
            .task { await store.start() }
            // Schüler-App: Hausaufgaben nach Änderungen in die Klassenordner im ByCS-Drive schreiben.
            .onChange(of: store.doc.hausaufgaben) { KlassenOrdner.shared.planen(store, abo) }
            .onChange(of: store.doc.proben) { KlassenOrdner.shared.planen(store, abo) }
            .onChange(of: store.doc.klassenStunden) { KlassenOrdner.shared.planen(store, abo) }
            .onChange(of: abo.ereignisse) { KlassenOrdner.shared.planen(store, abo) }
            .onChange(of: store.zustand) { _, z in if z == .bereit { KlassenOrdner.shared.planen(store, abo) } }
            .onChange(of: store.doc.klassen) { KlassenByCS.shared.planen(store) }
            .task {
                // Klassen über ByCS: übernehmen, Hausaufgaben der anderen Lehrkräfte und Notenlisten holen (alle 10 Minuten).
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                while !Task.isCancelled {
                    if store.zustand == .bereit, store.doc.einstellungen.schuelerApp != nil
                        || store.doc.klassen.contains(where: { $0.quelle != nil || $0.klassenleitung == true }) {
                        await KlassenByCS.shared.abgleichen(store)
                    }
                    try? await Task.sleep(nanoseconds: 600_000_000_000)
                }
            }
            .task {
                // Alle 5 Minuten abgleichen, solange die App offen ist.
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 300_000_000_000)
                    if store.zustand == .bereit { await store.sync() }
                }
            }
        }
        .onChange(of: phase) { _, neu in
            if neu == .background || neu == .active, store.zustand == .bereit {
                if neu == .active { store.sicherungWennNoetig() }
                Task { await store.sync() }
            }
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(after: .saveItem) {
                Button("Jetzt abgleichen") { Task { await store.sync() } }
                    .keyboardShortcut("s", modifiers: [.command])
            }
        }
        #endif

        #if os(macOS)
        // Korrigieren im eigenen Fenster: lässt sich mit dem grünen Knopf in den Vollbildmodus schalten.
        Window("Korrigieren", id: "korrigieren") {
            KorrekturView()
                .mitAppSperre()
                .schriftgroesse()
                .environmentObject(store)
                .environmentObject(abo)
        }
        .defaultSize(width: 1400, height: 900)

        // Tafel präsentieren: eigenes Fenster, öffnet sich im Vollbild (z. B. auf dem Beamer).
        Window("Tafel", id: "tafel") {
            TafelPraesentation()
                .mitAppSperre()
                .schriftgroesse()
                .environmentObject(store)
                .environmentObject(abo)
        }
        .defaultSize(width: 1280, height: 720)
        #endif
    }
}

/// Seitenleiste wie in Apples Apps. `Item` ist das zentrale Modul-Register:
/// ein neues Modul hier eintragen, dann erscheint es in der Seitenleiste und in den Eigenschaften.
/// Hat es Inhalt für die Startseite, zusätzlich in HeuteView.KarteTyp eine Kachel ergänzen.
struct RootView: View {
    enum Item: String, CaseIterable, Identifiable {
        case heute = "Heute", tag = "Dein Tag", unterricht = "Unterricht", schueler = "Schüler", noten = "Noten", hausaufgaben = "Hausaufgaben",
             proben = "Probentermine", listen = "Listen", tafel = "Tafel", kalender = "Kalender",
             belehrungen = "Belehrungen", drive = "ByCS-Drive", mail = "Dienstmail", schulmanager = "Schulmanager", klassen = "Klassen", schule = "Schule", sync = "Sync",
             austeilen = "Austeilen", korrigieren = "Korrigieren", zeugnisse = "Zeugnisse",
             blick = "Überblick", sitzplan = "Sitzplan", mitarbeit = "Mitarbeit",
             einstellungen = "Einstellungen"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .heute: return "sun.max"
            case .tag: return "play.circle"
            case .blick: return "eye"
            case .sitzplan: return "square.grid.3x3"
            case .mitarbeit: return "hand.raised"
            case .unterricht: return "book.pages"
            case .schueler: return "person.2"
            case .noten: return "list.number"
            case .hausaufgaben: return "pencil.and.list.clipboard"
            case .proben: return "doc.text.magnifyingglass"
            case .listen: return "checklist"
            case .tafel: return "rectangle.and.pencil.and.ellipsis"
            case .kalender: return "calendar"
            case .belehrungen: return "exclamationmark.shield"
            case .drive: return "folder"
            case .mail: return "envelope"
            case .schulmanager: return "graduationcap"
            case .klassen: return "person.3"
            case .schule: return "building.columns"
            case .sync: return "arrow.triangle.2.circlepath.icloud"
            case .einstellungen: return "gearshape"
            case .austeilen: return "square.and.arrow.up.on.square"
            case .korrigieren: return "pencil.and.scribble"
            case .zeugnisse: return "doc.text"
            }
        }
        /// Gedeckte Farbe des Symbols im iPad-Dock.
        var farbe: Color {
            switch self {
            case .heute, .tag: return Palette.ocker
            case .blick, .sitzplan, .mitarbeit: return Palette.salbei
            case .unterricht: return Palette.graublau
            case .tafel: return Palette.petrol
            case .schueler: return Palette.salbei
            case .noten: return Palette.gruen
            case .hausaufgaben: return Palette.flieder
            case .proben: return Palette.indigo
            case .listen: return Palette.altrosa
            case .kalender: return Palette.terrakotta
            case .belehrungen: return Palette.senf
            case .drive: return Palette.blau
            case .mail: return Palette.himmel
            case .schulmanager: return Palette.petrol
            case .austeilen, .korrigieren: return Palette.blau
            case .zeugnisse: return Palette.gruen
            case .klassen, .schule, .sync, .einstellungen: return Palette.grau
            }
        }
        static let module: [Item] = [.heute, .tag, .unterricht, .tafel, .blick, .schueler, .sitzplan, .mitarbeit, .noten, .hausaufgaben, .proben, .listen, .kalender, .belehrungen, .drive, .mail, .schulmanager]
        static let einstellungsEintraege: [Item] = [.einstellungen]
    }

    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @ObservedObject private var mail = MailBrowser.shared
    @State private var selection: Item? = {
        #if DEBUG
        // Für Screenshots im Simulator: Startmodul per Startargument „-demo.modul Noten“.
        if let m = UserDefaults.standard.string(forKey: "demo.modul"), let i = Item(rawValue: m) { return i }
        #endif
        return .heute
    }()
    @State private var anpassen = false
    @State private var sucheOffen = false
    /// Geführte Ersteinrichtung (nach dem ersten Einrichten oder über Einstellungen → Ersteinrichtung).
    @AppStorage(ErsteinrichtungAssistent.offenKey) private var ersteinrichtung = false
    /// Modulleiste eingeblendet (nur iPad und Mac, über das App-Symbol oben links).
    @State private var leisteOffen = false
    /// Einstellung: Modulleiste immer zeigen (true) oder nur über das App-Symbol einblenden (false).
    @AppStorage(ModulleisteWahl.schluessel) private var leisteImmer = false
    /// Mac: Leiste immer eingeblendet (Wunsch Manu). iPad: nach Einstellung (Standard flexibel).
    private var leisteFest: Bool {
        #if os(macOS)
        true
        #else
        leisteImmer
        #endif
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Module in der gewählten Reihenfolge, ohne ausgeblendete.
    private var module: [Item] {
        let e = store.doc.einstellungen
        let aus = Set(e.moduleAus ?? [])
        return ReihenfolgeAnpassen.ordnen(Item.module.map(\.rawValue), gespeichert: e.modulReihenfolge)
            .filter { !aus.contains($0) }.compactMap(Item.init(rawValue:))
    }

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        Group {
            #if os(iOS)
            if sizeClass == .regular {
                // iPad: vier Orte in einer schmalen Leiste, Inhalt im Vollbild.
                ortLayout
            } else {
                splitView
            }
            #else
            ortLayout
            #endif
        }
        .environment(\.sucheOeffnen) { sucheOffen = true }
        .sheet(isPresented: $sucheOffen) { SucheBlatt { selection = $0 } }
        .overlay(alignment: .bottom) { AktionsHinweis() }
        // Dienstmail im Hintergrund laden, damit der Zähler ungelesener Mails stimmt.
        .task { if module.contains(.mail) { mail.ladeStart() } }
        .sheet(isPresented: $ersteinrichtung) {
            ErsteinrichtungAssistent()
                .environmentObject(store)
                .environmentObject(abo)
        }
        .sheet(isPresented: $anpassen) {
            let e = store.doc.einstellungen
            ReihenfolgeAnpassen(titel: "Module",
                                eintraege: Item.module.map { .init(id: $0.rawValue, name: $0.rawValue, symbol: $0.symbol) },
                                reihenfolge: ReihenfolgeAnpassen.ordnen(Item.module.map(\.rawValue), gespeichert: e.modulReihenfolge),
                                aus: Set(e.moduleAus ?? []),
                                zusatz: nil) { r, a in
                store.aendern { d in
                    d.einstellungen.modulReihenfolge = r
                    d.einstellungen.moduleAus = a
                    d.einstellungen.geaendert = Date()
                }
            }
        }
    }

    /// iPad und Mac: Leiste mit den vier Orten (Jetzt, Unterricht, Klassen, Schreibtisch), Suche (⌘K) und Eigenschaften.
    @ViewBuilder private var ortLayout: some View {
        Group {
            if leisteFest {
                HStack(spacing: 0) {
                    OrtLeiste(selection: $selection, ungelesen: mail.ungelesen ?? 0) { sucheOffen = true }
                    detail(vollbild: true)
                }
            } else {
                // Flexibel: Inhalt im Vollbild, die Leiste schwebt über das Lehrerpult-Symbol oben links ein.
                ZStack(alignment: .leading) {
                    detail(vollbild: true)
                        .environment(\.modulleisteZeigen) { leisteOffen.toggle() }
                    if leisteOffen {
                        Color.black.opacity(0.16)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onTapGesture { leisteOffen = false }
                            .accessibilityLabel("Leiste schließen")
                            .accessibilityAddTraits(.isButton)
                            .transition(.opacity)
                        OrtLeiste(selection: Binding(get: { selection }, set: { selection = $0; leisteOffen = false }),
                                  ungelesen: mail.ungelesen ?? 0) { leisteOffen = false; sucheOffen = true }
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .shadow(color: .black.opacity(0.14), radius: 24, x: 4, y: 8)
                            .padding(.vertical, 10).padding(.leading, 10)
                            .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
                            .background { Button("") { leisteOffen = false }.keyboardShortcut(.cancelAction).opacity(0) }
                    }
                }
                .animation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.3), value: leisteOffen)
            }
        }
        .background(Palette.grund.ignoresSafeArea())
    }

    /// Bisheriges Layout: Module im Vollbild. Die Modulleiste schwebt erst ein, wenn man oben links
    /// auf das Lehrerpult-Symbol tippt, und verschwindet nach der Auswahl wieder.
    @ViewBuilder private var dockLayout: some View {
        if leisteFest {
            // Wie bisher: Modulleiste fest am linken Rand.
            HStack(spacing: 0) {
                ModulDock(module: module, selection: $selection, ungelesen: mail.ungelesen ?? 0)
                detail(vollbild: true)
            }
            .background(Palette.grund.ignoresSafeArea())
        } else {
            flexiblesLayout
        }
    }

    private var flexiblesLayout: some View {
        ZStack(alignment: .leading) {
            detail(vollbild: true)
                .environment(\.modulleisteZeigen) { leisteOffen.toggle() }
            if leisteOffen {
                Color.black.opacity(0.16)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { leisteOffen = false }
                    .accessibilityLabel("Modulleiste schließen")
                    .accessibilityAddTraits(.isButton)
                    .transition(.opacity)
                ModulDock(module: module,
                          selection: Binding(get: { selection }, set: { selection = $0; leisteOffen = false }),
                          ungelesen: mail.ungelesen ?? 0)
                    .shadow(color: .black.opacity(0.14), radius: 24, x: 4, y: 8)
                    .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
                    // Esc schließt die Leiste wieder.
                    .background { Button("") { leisteOffen = false }.keyboardShortcut(.cancelAction).opacity(0) }
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.3), value: leisteOffen)
        .background(Palette.grund.ignoresSafeArea())
    }

    /// Klassische Seitenleiste (Mac, iPhone, iPad in schmaler Split-View).
    private var splitView: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Module") {
                    ForEach(module) { m in
                        Label(m.rawValue, systemImage: m.symbol)
                            .badge(m == .mail ? (mail.ungelesen ?? 0) : 0)
                            .tag(m)
                    }
                }
                Section("Einstellungen") {
                    // Aufgeräumt (19.12.): alles Weitere steckt in der Einstellungs-Übersicht.
                    ForEach(Item.einstellungsEintraege) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                }
            }
            .navigationTitle("Lehrerpult")
            // Mit eigenem Hintergrund, damit die Liste beim Scrollen nicht unter dem Text durchscheint.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                SyncStatusLeiste()
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(.bar)
                    .overlay(alignment: .top) { Divider() }
            }
        } detail: {
            detail(vollbild: false)
        }
    }

    /// Module mit eigener Vollbild-Oberfläche (Web, Tafel) behalten die kleine Titelleiste.
    private var kleineTitelleiste: Bool {
        [.tafel, .drive, .mail, .schulmanager].contains(selection ?? .heute)
    }

    private var ort: Ort? { Ort.von(selection ?? .heute) }

    private func detail(vollbild: Bool) -> some View {
        NavigationStack {
            Group {
            switch selection ?? .heute {
            case .heute: HeuteView()
            case .tag: TagView()
            case .blick: UeberblickView()
            case .sitzplan: SitzplanView()
            case .mitarbeit: MitarbeitView()
            case .unterricht: UnterrichtView()
            case .schueler: SchuelerModulView()
            case .noten: if vollbild { NotenVerwaltungView() } else { NotenModulView() }
            case .zeugnisse: ZeugnisseTeil()
            case .austeilen: AusteilenView()
            case .korrigieren: KorrekturView()
            case .listen: ListenView()
            case .tafel: TafelView()
            case .hausaufgaben: HausaufgabenView()
            case .proben: ProbenView()
            case .kalender: KalenderView()
            case .belehrungen: BelehrungenView()
            case .drive: DriveView()
            case .mail: MailView()
            case .schulmanager: SchulmanagerView()
            case .klassen: KlassenView()
            case .schule: SchulEinstellungenView()
            case .sync: SyncEinstellungenView()
            case .einstellungen: EinstellungenUebersicht { anpassen = true }
            case let item:
                ContentUnavailableView(item.rawValue, systemImage: item.symbol,
                                       description: Text("Kommt in einer der nächsten Phasen."))
            }
            }
            // Inhalt immer oben beginnen: auch leere Bereiche nicht senkrecht mittig (Wunsch Manu).
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .environment(\.modulOeffnen) { selection = $0 }
            // Schulmanager-Links (Direktlinks, Kalender, Proben) bleiben in der App, alles andere wie bisher im Browser.
            .environment(\.openURL, OpenURLAction { url in
                guard SchulmanagerBrowser.istSchulmanager(url) else { return .systemAction }
                SchulmanagerBrowser.shared.oeffne(url)
                selection = .schulmanager
                return .handled
            })
            .environment(\.imOrt, vollbild && ort != nil)
            .safeAreaInset(edge: .top, spacing: 0) {
                if vollbild, let o = ort, o != .jetzt { OrtKopf(ort: o, selection: $selection) }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Austeilen/Löschen läuft weiter, wenn man woanders arbeitet: hier Fortschritt und Ergebnis.
                if selection != .austeilen { AusteilStatusLeiste { selection = .austeilen } }
            }
            .toolbar {
                if vollbild && !leisteFest && selection != .heute {
                    // Lehrerpult-Symbol oben links: blendet die Leiste ein (⌘0).
                    ToolbarItem(placement: .navigation) { ModulleisteKnopf() }
                }
            }
            #if os(iOS)
            .toolbar {
                // Im Ort steht der Titel groß im Kopf; die Leiste darüber trägt nur die Knöpfe.
                if vollbild, let o = ort, o != .jetzt { ToolbarItem(placement: .principal) { Text("") } }
            }
            .navigationBarTitleDisplayMode(vollbild && (ort == nil || ort == .jetzt) && !kleineTitelleiste ? .large : (vollbild ? .inline : .automatic))
            #endif
        }
        // Neuer Ort oder Bereich: geöffnete Unterseiten (z. B. Einstellungen → Dienstmail) schließen.
        .id(selection)
    }
}

/// Eigenschaften: Modulleiste fest zeigen oder flexibel über das App-Symbol einblenden.
struct ModulleisteWahl: View {
    static let schluessel = "v2.modulleisteImmer"
    @AppStorage(schluessel) private var immer = false

    var body: some View {
        Section {
            Picker("Modulleiste", selection: $immer) {
                Text("Flexibel").tag(false)
                Text("Immer zeigen").tag(true)
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Modulleiste")
        } footer: {
            Text(immer ? "Die Modulleiste steht immer am linken Rand."
                 : "Module starten im Vollbild. Die Modulleiste erscheint über das Lehrerpult-Symbol oben links (Mac: ⌘0).")
        }
    }
}

/// Lehrerpult-Symbol oben links in jedem Modul: öffnet die Modulleiste.
/// Ein Punkt am Symbol zeigt ungelesene Dienstmails.
struct ModulleisteKnopf: View {
    var groesse: CGFloat = 30
    @Environment(\.modulleisteZeigen) private var zeigen
    @ObservedObject private var mail = MailBrowser.shared

    var body: some View {
        Button(action: zeigen) {
            AppSymbol(groesse: groesse)
                .overlay(alignment: .topTrailing) {
                    if (mail.ungelesen ?? 0) > 0 {
                        Circle().fill(Palette.terrakotta)
                            .frame(width: 10, height: 10)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                            .offset(x: 3, y: -3)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut("0", modifiers: .command)
        .help("Module zeigen (⌘0)")
        .accessibilityLabel("Module zeigen")
    }
}

/// Schwebendes Dock am linken Rand (iPad und Mac): App-Symbole mit Beschriftung, Sync-Status unten.
struct ModulDock: View {
    let module: [RootView.Item]
    @Binding var selection: RootView.Item?
    let ungelesen: Int

    /// Verfügbare Höhe des Docks (gemessen), daraus ergibt sich die Größe der Symbole.
    @State private var verfuegbar: CGFloat = 700

    /// Knopfhöhe so groß wie möglich, aber so, dass alle Module ohne Scrollen hineinpassen.
    private var hoehe: CGFloat {
        let anzahl = CGFloat(module.count + 1)
        // abziehen: Rand oben/unten 20, Trennlinie 9, Sync-Anzeige samt Rand 44, Abstände zwischen den Knöpfen
        let frei = verfuegbar - 20 - 9 - 44 - 2 * (anzahl - 1)
        return min(116, max(36, (frei / anzahl).rounded(.down)))
    }
    private var breite: CGFloat { max(84, DockKnopf.groesseFuer(hoehe) + 36) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 2) {
                    ForEach(module) { knopf($0, hoehe: hoehe) }
                    Rectangle().fill(.quaternary).frame(width: 40, height: 1).padding(.vertical, 4)
                    knopf(.einstellungen, hoehe: hoehe)
                }
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            SyncStatusLeiste(kompakt: true)
                .padding(.top, 4).padding(.bottom, 8)
        }
        .frame(maxHeight: .infinity)
        .background(GeometryReader { g in
            Color.clear
                .onAppear { verfuegbar = g.size.height }
                .onChange(of: g.size.height) { _, h in verfuegbar = h }
        })
        .frame(width: breite)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.regularMaterial)
                .shadow(color: .black.opacity(0.07), radius: 9, y: 4)
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.primary.opacity(0.06)))
        .padding(.vertical, 8)
        .padding(.leading, 8)
    }

    private func knopf(_ m: RootView.Item, hoehe: CGFloat) -> some View {
        let aktiv: Bool
        if m == .einstellungen {
            aktiv = selection.map { [RootView.Item.einstellungen, .klassen, .schule, .sync].contains($0) } ?? false
        } else {
            aktiv = selection == m
        }
        return DockKnopf(titel: m.rawValue, symbol: m.symbol, farbe: m.farbe, aktiv: aktiv,
                         badge: m == .mail ? ungelesen : 0, hoehe: hoehe, appIcon: m == .heute) { selection = m }
    }
}

struct DockKnopf: View {
    let titel: String
    let symbol: String
    let farbe: Color
    let aktiv: Bool
    let badge: Int
    /// Gesamthöhe des Knopfs; Symbol und Schrift werden danach skaliert (Standard 56).
    var hoehe: CGFloat = 56
    /// Statt des Symbols das App-Icon zeigen (Modul „Heute“).
    var appIcon = false
    let aktion: () -> Void

    /// Symbolgröße zur Knopfhöhe: Höhe minus Beschriftung und Abstände, höchstens 80 pt.
    /// Höhe minus Beschriftung (Zeilenhöhe ≈ 1,25 × Schrift) und 6 pt Abstände, höchstens 80 pt.
    static func groesseFuer(_ hoehe: CGFloat) -> CGFloat {
        min(80, max(18, hoehe - (schrift(hoehe) * 1.25).rounded(.up) - 6))
    }
    static func schrift(_ hoehe: CGFloat) -> CGFloat { hoehe < 60 ? 9 : hoehe < 85 ? 10 : hoehe < 105 ? 11 : 12 }
    private var symbolGroesse: CGFloat { Self.groesseFuer(hoehe) }

    @ViewBuilder private var symbolBild: some View {
        if appIcon {
            AppSymbol(groesse: symbolGroesse)
        } else if Stil.aktuell == .fokus {
            // Fokus: Liniensymbol ohne Farbfläche, das aktive Modul in der Hauptfarbe.
            Image(systemName: symbol)
                .font(.system(size: symbolGroesse * 0.52, weight: aktiv ? .semibold : .regular))
                .foregroundStyle(aktiv ? Color.accentColor : Color.secondary)
                .frame(width: symbolGroesse, height: symbolGroesse)
        } else {
            RoundedRectangle(cornerRadius: symbolGroesse / 4, style: .continuous)
                .fill(farbe)
                .frame(width: symbolGroesse, height: symbolGroesse)
                .overlay {
                    Image(systemName: symbol)
                        .font(.system(size: symbolGroesse * 0.47, weight: .semibold))
                        .foregroundStyle(Palette.symbolWeiss)
                }
                // Fläche immer im dunklen Ton wie das App-Icon, auch im Dunkelmodus.
                .environment(\.colorScheme, .light)
        }
    }

    var body: some View {
        Button(action: aktion) {
            VStack(spacing: 2) {
                symbolBild
                    .overlay(alignment: .topTrailing) {
                        if badge > 0 {
                            Text("\(badge)")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4).frame(minWidth: 17, minHeight: 17)
                                .background(Capsule().fill(Palette.terrakotta))
                                .overlay(Capsule().strokeBorder(.white, lineWidth: 2))
                                .offset(x: 8, y: -5)
                        }
                    }
                Text(titel)
                    .font(.system(size: Self.schrift(hoehe), weight: aktiv ? .semibold : .medium))
                    .tracking(-0.2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundStyle(aktiv ? Color.primary : Color.secondary)
            }
            .frame(width: max(78, symbolGroesse + 30))
            .frame(height: hoehe)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(aktiv ? Color.primary.opacity(0.08) : Color.clear))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        #if os(iOS)
        .hoverEffect(.highlight)
        #endif
        .help(titel)
        .accessibilityLabel(titel)
        .accessibilityAddTraits(aktiv ? .isSelected : [])
    }
}

/// Einstellungen (Wunsch Manu 17.12., aufgeräumt 19.12.): oben der Stand der Einrichtung,
/// darunter dieselbe Reihenfolge wie bei der Einrichtung, in Alltagssprache. Seiten mit nur einem Eintrag öffnen direkt.
struct EinstellungenUebersicht: View {
    let eigenschaften: () -> Void
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var mail = MailBrowser.shared
    @ObservedObject private var sperre = AppSperre.shared

    var body: some View {
        Form {
            Section {
                EinrichtungStatusKarte()
            }
            Section {
                NavigationLink { SicherheitEinstellungenView() } label: {
                    EinstellungZeile("Sicherheit", sperre.an ? "App-Sperre an, Sync-Passwort ändern" : "App-Sperre ist aus!",
                                     "lock.shield", Palette.gruen)
                }
                NavigationLink { SyncEinstellungenView() } label: {
                    EinstellungZeile("ByCS-Drive & Abgleich", "Anmeldung, Abgleich der Geräte, Schülerheft",
                                     "arrow.triangle.2.circlepath.icloud", Palette.blau)
                }
                NavigationLink { SicherungenView() } label: {
                    EinstellungZeile("Sicherungen und Papierkorb", "Gelöschtes zurückholen, früheren Stand wiederherstellen",
                                     "clock.arrow.circlepath", Palette.salbei)
                }
                NavigationLink { DienstmailEinstellungen() } label: {
                    EinstellungZeile("Dienstmail", mail.gespeicherteAnmeldung ? "Angemeldet als \(mail.gespeicherterBenutzer)" : "Noch nicht angemeldet",
                                     "envelope", Palette.himmel)
                }
            } header: {
                Text("Anmeldungen")
            }
            Section {
                NavigationLink { KlassenView() } label: {
                    EinstellungZeile("Klassen", klassenText, "person.3", Palette.salbei)
                }
                NavigationLink { UnterrichtEinstellungen() } label: {
                    EinstellungZeile("Stundenplan", "Stunden, Pausenaufsichten, Zeiten, Fächerfarben", "tablecells", Palette.ocker)
                }
                BlattEintrag("Zeugnisse", "Schulleitung, Unterschriften, Textbausteine", "doc.text", Palette.altrosa) {
                    ZeugnisVorgabenView().grossesBlatt()
                }
            } header: {
                Text("Klassen und Unterricht")
            }
            Section {
                NavigationLink { SchulEinstellungenView() } label: {
                    EinstellungZeile("Schule", "Name, Ort und Logo für Ausdrucke", "building.columns", Palette.graublau)
                }
                BlattEintrag("Kalender", "Schulmanager-Termine und andere Kalender einbinden", "calendar", Palette.terrakotta) {
                    KalenderAboView()
                }
            } header: {
                Text("Schule und Termine")
            }
            Section {
                NavigationLink { DarstellungEinstellungen(eigenschaften: eigenschaften) } label: {
                    EinstellungZeile("Aussehen", "Design, Schriftgröße, Module ein- und ausblenden", "paintbrush", Palette.flieder)
                }
                BlattEintrag("Direktlinks", "Knöpfe zu Schulmanager, edoop und Co. auf der Startseite", "arrow.up.forward.app", Palette.indigo) {
                    DirektlinksBearbeiten(links: store.doc.einstellungen.direktlinks ?? Direktlink.standard) { neu in
                        store.aendern { d in
                            d.einstellungen.direktlinks = neu
                            d.einstellungen.geaendert = Date()
                        }
                    }
                }
            } header: {
                Text("Aussehen")
            }
            Section {
                Button { ErsteinrichtungAssistent.starten(erstesGeraet: true) } label: {
                    EinstellungZeile("Einrichtung noch einmal ansehen", "Alle Schritte mit Anleitung", "list.bullet.clipboard", Palette.petrol)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                NavigationLink { ImpressumView() } label: {
                    EinstellungZeile("Impressum & Datenschutz", nil, "info.circle", Palette.grau)
                }
            } header: {
                Text("Hilfe")
            } footer: {
                Text(Copyright.text).frame(maxWidth: .infinity).padding(.top, 24)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Einstellungen")
    }

    private var klassenText: String {
        let n = store.klassen.count
        switch n {
        case 0: return "Noch keine Klasse angelegt"
        case 1: return "1 Klasse: \(store.klassen[0].name)"
        default: return "\(n) Klassen: " + store.klassen.map(\.name).joined(separator: ", ")
        }
    }
}

/// Zeile mit farbigem Symbol, Titel und kurzer Beschreibung.
struct EinstellungZeile: View {
    let titel: String
    let unter: String?
    let symbol: String
    let farbe: Color
    init(_ titel: String, _ unter: String?, _ symbol: String, _ farbe: Color) {
        self.titel = titel; self.unter = unter; self.symbol = symbol; self.farbe = farbe
    }
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(farbe))
            VStack(alignment: .leading, spacing: 1) {
                Text(titel)
                if let unter { Text(unter).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
        }
        .padding(.vertical, 2)
    }
}

/// Unterseite: Zeile, die ein Blatt öffnet.
private struct BlattZeile<Ziel: View>: View {
    let titel: String
    let symbol: String
    @ViewBuilder var ziel: () -> Ziel
    @State private var offen = false
    var body: some View {
        Button { offen = true } label: {
            HStack {
                Label(titel, systemImage: symbol)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $offen) { ziel() }
    }
}

struct DarstellungEinstellungen: View {
    let eigenschaften: () -> Void
    var body: some View {
        Form {
            StilWahl()
            SchriftgroesseWahl()
            #if os(iOS)
            ModulleisteWahl()
            #endif
            Section("Module") {
                Button(action: eigenschaften) { Label("Module anordnen und ausblenden", systemImage: "slider.horizontal.3") }
            }
        }
        .navigationTitle("Aussehen")
    }
}

struct UnterrichtEinstellungen: View {
    var body: some View {
        Form {
            Section("Mein Stundenplan") {
                BlattZeile(titel: "Stundenplan und Pausenaufsichten", symbol: "tablecells") { StundenplanVorlageView() }
                BlattZeile(titel: "Stunden- und Pausenzeiten", symbol: "clock") { StundenzeitenView() }
                BlattZeile(titel: "Fächerfarben", symbol: "paintpalette") { FachFarbenView() }
            }
            Section("Für die Klasse") {
                BlattZeile(titel: "Klassenstundenplan fürs Schülerheft", symbol: "person.3.sequence") { KlassenStundenplanView() }
            }
        }
        .navigationTitle("Stundenplan")
    }
}

/// Übersicht: Zeile mit farbigem Symbol, die direkt ein Blatt öffnet (statt einer Unterseite mit nur einem Eintrag).
private struct BlattEintrag<Ziel: View>: View {
    let titel: String
    let unter: String?
    let symbol: String
    let farbe: Color
    @ViewBuilder var ziel: () -> Ziel
    @State private var offen = false
    init(_ titel: String, _ unter: String?, _ symbol: String, _ farbe: Color, @ViewBuilder ziel: @escaping () -> Ziel) {
        self.titel = titel; self.unter = unter; self.symbol = symbol; self.farbe = farbe; self.ziel = ziel
    }
    var body: some View {
        Button { offen = true } label: {
            HStack {
                EinstellungZeile(titel, unter, symbol, farbe)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $offen) { ziel() }
    }
}

/// Dienstmail-Anmeldung hinterlegen. Gespeichert nur im Schlüsselbund dieses Geräts, nicht in der Sync-Datei.
struct DienstmailEinstellungen: View {
    @ObservedObject private var mail = MailBrowser.shared
    @State private var benutzer = ""
    @State private var passwort = ""
    @State private var gespeichert = false
    @State private var zurueckgesetzt = false

    var body: some View {
        Form {
            Section {
                TextField("Benutzername oder E-Mail", text: $benutzer)
                    .textContentType(.username)
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    #endif
                    .autocorrectionDisabled()
                SecureField("Passwort", text: $passwort)
                    .textContentType(.password)
                Button(mail.gespeicherteAnmeldung ? "Anmeldung ändern" : "Anmeldung speichern", systemImage: "key") {
                    mail.anmeldungSpeichern(benutzer: benutzer.trimmingCharacters(in: .whitespaces), passwort: passwort)
                    passwort = ""
                    gespeichert = true
                }
                .disabled(benutzer.trimmingCharacters(in: .whitespaces).isEmpty || passwort.isEmpty)
                if passwort.isEmpty {
                    Text("Zum Speichern das Passwort eingeben.").font(.caption).foregroundStyle(.secondary)
                }
                if gespeichert {
                    Label("Gespeichert. Die Dienstmail meldet sich damit an.", systemImage: "checkmark.circle")
                        .foregroundStyle(Palette.salbei)
                }
            } header: {
                Text("Anmeldung mail.schule.bayern.de")
            } footer: {
                Text("Wird nur im Schlüsselbund dieses Geräts gespeichert, nicht im ByCS-Drive.")
            }
            if mail.gespeicherteAnmeldung {
                Section {
                    Button("Gespeicherte Anmeldung löschen", systemImage: "key.slash", role: .destructive) {
                        mail.anmeldungVergessen()
                        benutzer = ""
                        gespeichert = false
                    }
                }
            }
            Section {
                Button("Anmeldung zurücksetzen", systemImage: "arrow.counterclockwise") {
                    mail.anmeldungZuruecksetzen()
                    zurueckgesetzt = true
                }
                if zurueckgesetzt {
                    Label("Zurückgesetzt. Die Dienstmail meldet sich neu an.", systemImage: "checkmark.circle")
                        .foregroundStyle(Palette.salbei)
                }
            } footer: {
                Text("Hilft, wenn die Anmeldeseite nur „Es ist ein Fehler aufgetreten“ zeigt: Die App löscht die Anmelde-Cookies der Dienstmail und meldet sich neu an. Gespeicherte Zugangsdaten bleiben erhalten.")
            }
        }
        .navigationTitle("Dienstmail")
        .onAppear { benutzer = mail.gespeicherterBenutzer }
    }
}

/// Kleine Anzeige unten in der Seitenleiste: abgeglichen, läuft oder Fehler.
/// `kompakt`: zweizeilig fürs iPad-Dock; antippen gleicht sofort ab.
struct SyncStatusLeiste: View {
    @EnvironmentObject private var store: SyncStore
    var kompakt = false

    var body: some View {
        if kompakt {
            Button { Task { await store.sync() } } label: {
                VStack(spacing: 2) {
                    if store.syncLaeuft {
                        ProgressView().controlSize(.mini).frame(height: 18)
                        Text("läuft …")
                    } else if store.syncFehler != nil {
                        Image(systemName: "exclamationmark.icloud").foregroundStyle(Palette.terrakotta).font(.system(size: 16))
                        Text("Fehler")
                    } else if let d = store.letzterSync {
                        Image(systemName: "checkmark.icloud").foregroundStyle(Palette.salbei).font(.system(size: 16))
                        Text(d, format: .dateTime.hour().minute())
                    } else {
                        Image(systemName: "icloud.slash").font(.system(size: 16))
                        Text("—")
                    }
                }
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(width: 68)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(store.syncLaeuft)
            .accessibilityLabel("Jetzt abgleichen")
        } else {
            HStack(spacing: 6) {
                if store.syncLaeuft {
                    ProgressView().controlSize(.mini)
                    Text("Wird abgeglichen …")
                } else if store.syncFehler != nil {
                    Image(systemName: "exclamationmark.icloud").foregroundStyle(Palette.terrakotta)
                    Text("Abgleich fehlgeschlagen")
                } else if let d = store.letzterSync {
                    Image(systemName: "checkmark.icloud").foregroundStyle(Palette.salbei)
                    Text("Abgeglichen \(d, format: .dateTime.hour().minute())")
                } else {
                    Image(systemName: "icloud.slash").foregroundStyle(.secondary)
                    Text("Noch nicht abgeglichen")
                }
                Spacer()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

/// Aus einem Modul in ein anderes springen (z. B. Schülerübersicht → Noten).
struct ModulOeffnenKey: EnvironmentKey {
    static let defaultValue: (RootView.Item) -> Void = { _ in }
}

/// Blendet die Modulleiste ein bzw. aus (iPad und Mac).
struct ModulleisteZeigenKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var modulleisteZeigen: () -> Void {
        get { self[ModulleisteZeigenKey.self] }
        set { self[ModulleisteZeigenKey.self] = newValue }
    }
    var modulOeffnen: (RootView.Item) -> Void {
        get { self[ModulOeffnenKey.self] }
        set { self[ModulOeffnenKey.self] = newValue }
    }
}
