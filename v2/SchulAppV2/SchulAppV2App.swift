import SwiftUI

@main
struct SchulAppV2App: App {
    @StateObject private var store = SyncStore()
    @StateObject private var abo = KalenderAbo()
    @Environment(\.scenePhase) private var phase

    init() { Stil.schriftenLaden() }

    var body: some Scene {
        WindowGroup {
            Group {
                switch store.zustand {
                case .startet: ProgressView()
                case .einrichten: EinrichtungView()
                case .bereit: RootView()
                }
            }
            .schriftgroesse()
            .environmentObject(store)
            .environmentObject(abo)
            .task { await store.start() }
            // Schüler-App: Hausaufgaben nach Änderungen in die Klassenordner im ByCS-Drive schreiben.
            .onChange(of: store.doc.hausaufgaben) { KlassenOrdner.shared.planen(store, abo) }
            .onChange(of: store.doc.proben) { KlassenOrdner.shared.planen(store, abo) }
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
                .schriftgroesse()
                .environmentObject(store)
                .environmentObject(abo)
        }
        .defaultSize(width: 1400, height: 900)

        // Tafel präsentieren: eigenes Fenster, öffnet sich im Vollbild (z. B. auf dem Beamer).
        Window("Tafel", id: "tafel") {
            TafelPraesentation()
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
        case heute = "Heute", unterricht = "Unterricht", schueler = "Schüler", noten = "Noten", hausaufgaben = "Hausaufgaben",
             proben = "Probentermine", listen = "Listen", tafel = "Tafel", kalender = "Kalender",
             belehrungen = "Belehrungen", drive = "ByCS-Drive", mail = "Dienstmail", klassen = "Klassen", schule = "Schule", sync = "Sync"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .heute: return "sun.max"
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
            case .klassen: return "person.3"
            case .schule: return "building.columns"
            case .sync: return "arrow.triangle.2.circlepath.icloud"
            }
        }
        static let module: [Item] = [.heute, .unterricht, .tafel, .schueler, .noten, .hausaufgaben, .proben, .listen, .kalender, .belehrungen, .drive, .mail]
        static let einstellungen: [Item] = [.klassen, .schule, .sync]
    }

    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var mail = MailBrowser.shared
    @State private var selection: Item? = .heute
    @State private var anpassen = false

    /// Module in der gewählten Reihenfolge, ohne ausgeblendete.
    private var module: [Item] {
        let e = store.doc.einstellungen
        let aus = Set(e.moduleAus ?? [])
        return ReihenfolgeAnpassen.ordnen(Item.module.map(\.rawValue), gespeichert: e.modulReihenfolge)
            .filter { !aus.contains($0) }.compactMap(Item.init(rawValue:))
    }

    var body: some View {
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
                    ForEach(Item.einstellungen) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                    Button { anpassen = true } label: { Label("Eigenschaften", systemImage: "slider.horizontal.3") }
                        .buttonStyle(.plain)
                }
            }
            .navigationTitle("Teach4All")
            // Dienstmail im Hintergrund laden, damit der Zähler ungelesener Mails stimmt.
            .task { if module.contains(.mail) { mail.ladeStart() } }
            .safeAreaInset(edge: .bottom) { SyncStatusLeiste().padding(10) }
            .sheet(isPresented: $anpassen) {
                let e = store.doc.einstellungen
                ReihenfolgeAnpassen(titel: "Eigenschaften: Module",
                                    eintraege: Item.module.map { .init(id: $0.rawValue, name: $0.rawValue, symbol: $0.symbol) },
                                    reihenfolge: ReihenfolgeAnpassen.ordnen(Item.module.map(\.rawValue), gespeichert: e.modulReihenfolge),
                                    aus: Set(e.moduleAus ?? []),
                                    zusatz: AnyView(SchriftgroesseWahl())) { r, a in
                    store.aendern { d in
                        d.einstellungen.modulReihenfolge = r
                        d.einstellungen.moduleAus = a
                        d.einstellungen.geaendert = Date()
                    }
                }
            }
        } detail: {
            NavigationStack {
                Group {
                switch selection ?? .heute {
                case .heute: HeuteView()
                case .unterricht: UnterrichtView()
                case .schueler: SchuelerModulView()
                case .noten: NotenModulView()
                case .listen: ListenView()
                case .tafel: TafelView()
                case .hausaufgaben: HausaufgabenView()
                case .proben: ProbenView()
                case .kalender: KalenderView()
                case .belehrungen: BelehrungenView()
                case .drive: DriveView()
                case .mail: MailView()
                case .klassen: KlassenView()
                case .schule: SchulEinstellungenView()
                case .sync: SyncEinstellungenView()
                case let item:
                    ContentUnavailableView(item.rawValue, systemImage: item.symbol,
                                           description: Text("Kommt in einer der nächsten Phasen."))
                }
                }
                .environment(\.modulOeffnen) { selection = $0 }
                #if os(macOS)
                // Am Mac lässt sich der Fenstertitel nicht gestalten: Überschrift im Stil der App über dem Modul.
                .safeAreaInset(edge: .top, spacing: 0) {
                    if let m = selection, m != .heute, m != .tafel {
                        SeitenKopf(titel: m.rawValue, groesse: 30)
                            .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 8)
                            .background(.bar)
                    }
                }
                .ohneSeitentitel()
                #endif
            }
        }
    }
}

/// Kleine Anzeige unten in der Seitenleiste: abgeglichen, läuft oder Fehler.
struct SyncStatusLeiste: View {
    @EnvironmentObject private var store: SyncStore

    var body: some View {
        HStack(spacing: 6) {
            if store.syncLaeuft {
                ProgressView().controlSize(.mini)
                Text("Wird abgeglichen …")
            } else if store.syncFehler != nil {
                Image(systemName: "exclamationmark.icloud").foregroundStyle(.red)
                Text("Abgleich fehlgeschlagen")
            } else if let d = store.letzterSync {
                Image(systemName: "checkmark.icloud").foregroundStyle(.green)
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

/// Aus einem Modul in ein anderes springen (z. B. Schülerübersicht → Noten).
struct ModulOeffnenKey: EnvironmentKey {
    static let defaultValue: (RootView.Item) -> Void = { _ in }
}

extension EnvironmentValues {
    var modulOeffnen: (RootView.Item) -> Void {
        get { self[ModulOeffnenKey.self] }
        set { self[ModulOeffnenKey.self] = newValue }
    }
}
