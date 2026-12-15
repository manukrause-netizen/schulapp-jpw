import SwiftUI

/// Module ein- und ausblenden und durch Ziehen sortieren (Eigenschaften).
struct ReihenfolgeAnpassen: View {
    struct Eintrag: Identifiable { let id: String; let name: String; let symbol: String }

    @Environment(\.dismiss) private var dismiss
    let titel: String
    let eintraege: [Eintrag]
    @State var reihenfolge: [String]
    @State var aus: Set<String>
    /// Zusätzlicher Bereich oben (z. B. Schriftgröße in den Eigenschaften).
    var zusatz: AnyView? = nil
    /// Was „Standard wiederherstellen“ ausblendet.
    var standardAus: Set<String> = []
    let speichern: ([String], [String]) -> Void

    /// Gespeicherte Reihenfolge mit neuen Einträgen am Ende.
    /// Neue Einträge kommen an ihre Standardstelle (hinter ihren Vorgänger in `alle`).
    static func ordnen(_ alle: [String], gespeichert: [String]?) -> [String] {
        var g = (gespeichert ?? []).filter { alle.contains($0) }
        guard !g.isEmpty else { return alle }
        for (i, neu) in alle.enumerated() where !g.contains(neu) {
            let vorher = alle[..<i].last { g.contains($0) }
            let pos = vorher.flatMap { g.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
            g.insert(neu, at: pos)
        }
        return g
    }

    private func eintrag(_ id: String) -> Eintrag? { eintraege.first { $0.id == id } }

    var body: some View {
        NavigationStack {
            List {
                if let zusatz { zusatz }
                Section {
                    ForEach(reihenfolge, id: \.self) { id in
                        if let e = eintrag(id) {
                            HStack(spacing: 10) {
                                Toggle(isOn: Binding(get: { !aus.contains(id) },
                                                     set: { an in if an { aus.remove(id) } else { aus.insert(id) } })) {
                                    Label(e.name, systemImage: e.symbol)
                                }
                            }
                        }
                    }
                    .onMove { reihenfolge.move(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    Text("Schalter: ein- oder ausblenden. Ziehen am Griff: Reihenfolge ändern. Gilt auf allen deinen Geräten.")
                }
                Section {
                    Button("Standard wiederherstellen") {
                        reihenfolge = eintraege.map(\.id)
                        aus = standardAus
                    }
                }
            }
            #if os(iOS)
            // Griffe zum Ziehen immer zeigen (Sortieren nur durch Ziehen).
            .environment(\.editMode, .constant(.active))
            #endif
            .navigationTitle(titel)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { speichern(reihenfolge, Array(aus)); dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 480)
        #endif
    }
}
