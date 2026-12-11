import SwiftUI

@main
struct SchulAppV2App: App {
    @StateObject private var store = SyncStore()
    @StateObject private var abo = KalenderAbo()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                switch store.zustand {
                case .startet: ProgressView()
                case .einrichten: EinrichtungView()
                case .bereit: RootView()
                }
            }
            .environmentObject(store)
            .environmentObject(abo)
            .task { await store.start() }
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
    }
}

/// Seitenleiste wie in Apples Apps. Belehrungen und Direktlinks folgen.
struct RootView: View {
    enum Item: String, CaseIterable, Identifiable {
        case heute = "Heute", unterricht = "Unterricht", schueler = "Schüler", noten = "Noten", hausaufgaben = "Hausaufgaben",
             proben = "Probentermine", listen = "Listen", kalender = "Kalender",
             belehrungen = "Belehrungen", klassen = "Klassen", sync = "Sync"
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
            case .kalender: return "calendar"
            case .belehrungen: return "exclamationmark.shield"
            case .klassen: return "person.3"
            case .sync: return "arrow.triangle.2.circlepath.icloud"
            }
        }
        static let module: [Item] = [.heute, .unterricht, .schueler, .noten, .hausaufgaben, .proben, .listen, .kalender, .belehrungen]
        static let einstellungen: [Item] = [.klassen, .sync]
    }

    @EnvironmentObject private var store: SyncStore
    @State private var selection: Item? = .heute

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Module") {
                    ForEach(Item.module) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                }
                Section("Einstellungen") {
                    ForEach(Item.einstellungen) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                }
            }
            .navigationTitle("SchulApp")
            .safeAreaInset(edge: .bottom) { SyncStatusLeiste().padding(10) }
        } detail: {
            NavigationStack {
                switch selection ?? .heute {
                case .heute: HeuteView()
                case .unterricht: UnterrichtView()
                case .schueler: SchuelerModulView()
                case .noten: NotenModulView()
                case .listen: ListenView()
                case .hausaufgaben: HausaufgabenView()
                case .proben: ProbenView()
                case .kalender: KalenderView()
                case .klassen: KlassenView()
                case .sync: SyncEinstellungenView()
                case let item:
                    ContentUnavailableView(item.rawValue, systemImage: item.symbol,
                                           description: Text("Kommt in einer der nächsten Phasen."))
                }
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
