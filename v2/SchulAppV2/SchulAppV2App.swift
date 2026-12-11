import SwiftUI

@main
struct SchulAppV2App: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        #if os(macOS)
        .defaultSize(width: 1000, height: 700)
        #endif
    }
}

/// Grundgerüst der Seitenleiste. In Phase 1 ist nur der Sync-Test aktiv,
/// die Module folgen ab Phase 2.
struct RootView: View {
    enum Item: String, CaseIterable, Identifiable {
        case heute = "Heute", stundenplanung = "Stundenplanung", hausaufgaben = "Hausaufgaben",
             proben = "Probentermine", listen = "Listen", kalender = "Kalender",
             belehrungen = "Belehrungen", synctest = "Sync-Test"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .heute: return "sun.max"
            case .stundenplanung: return "book.pages"
            case .hausaufgaben: return "pencil.and.list.clipboard"
            case .proben: return "doc.text.magnifyingglass"
            case .listen: return "checklist"
            case .kalender: return "calendar"
            case .belehrungen: return "exclamationmark.shield"
            case .synctest: return "arrow.triangle.2.circlepath.icloud"
            }
        }
    }

    @State private var selection: Item? = .synctest

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Module") {
                    ForEach(Item.allCases.filter { $0 != .synctest }) { item in
                        Label(item.rawValue, systemImage: item.symbol).tag(item)
                    }
                }
                Section("Entwicklung") {
                    Label(Item.synctest.rawValue, systemImage: Item.synctest.symbol).tag(Item.synctest)
                }
            }
            .navigationTitle("SchulApp")
        } detail: {
            NavigationStack {
                switch selection {
                case .synctest, .none:
                    SyncTestView()
                case .some(let item):
                    ContentUnavailableView(item.rawValue, systemImage: item.symbol,
                                           description: Text("Kommt in einer der nächsten Phasen."))
                }
            }
        }
    }
}
