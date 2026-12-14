import SwiftUI

/// Einträge ein- und ausblenden und in der Reihenfolge verschieben (Heute-Karten, Module).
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
    /// Größe je Eintrag (Rohwert von KachelGroesse), nur wenn `mitGroesse`.
    @State var groessen: [String: String] = [:]
    var mitGroesse = false
    let speichern: ([String], [String], [String: String]) -> Void

    /// Gespeicherte Reihenfolge mit neuen Einträgen am Ende.
    static func ordnen(_ alle: [String], gespeichert: [String]?) -> [String] {
        let g = (gespeichert ?? []).filter { alle.contains($0) }
        return g + alle.filter { !g.contains($0) }
    }

    private func eintrag(_ id: String) -> Eintrag? { eintraege.first { $0.id == id } }

    private func schiebe(_ id: String, um d: Int) {
        guard let i = reihenfolge.firstIndex(of: id), reihenfolge.indices.contains(i + d) else { return }
        reihenfolge.swapAt(i, i + d)
    }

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
                                if mitGroesse {
                                    Picker("Größe", selection: Binding(
                                        get: { groessen[id].flatMap(KachelGroesse.init(rawValue:)) ?? .klein },
                                        set: { groessen[id] = $0 == .klein ? nil : $0.rawValue })) {
                                        ForEach(KachelGroesse.allCases) { Text($0.name).tag($0) }
                                    }
                                    .labelsHidden().pickerStyle(.menu).fixedSize()
                                    .accessibilityLabel("Größe \(e.name)")
                                }
                                Button { schiebe(id, um: -1) } label: { Image(systemName: "chevron.up") }
                                    .buttonStyle(.borderless).disabled(reihenfolge.first == id)
                                    .accessibilityLabel("\(e.name) nach oben")
                                Button { schiebe(id, um: 1) } label: { Image(systemName: "chevron.down") }
                                    .buttonStyle(.borderless).disabled(reihenfolge.last == id)
                                    .accessibilityLabel("\(e.name) nach unten")
                            }
                        }
                    }
                    .onMove { reihenfolge.move(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    Text(mitGroesse ? "Schalter: ein- oder ausblenden. Menü: Größe der Kachel. Pfeile oder Ziehen: Reihenfolge ändern. Gilt auf allen deinen Geräten." : "Schalter: ein- oder ausblenden. Pfeile oder Ziehen: Reihenfolge ändern. Gilt auf allen deinen Geräten.")
                }
                Section {
                    Button("Standard wiederherstellen") {
                        reihenfolge = eintraege.map(\.id)
                        aus = standardAus
                        groessen = [:]
                    }
                }
            }
            .navigationTitle(titel)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { speichern(reihenfolge, Array(aus), groessen); dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 480)
        #endif
    }
}
