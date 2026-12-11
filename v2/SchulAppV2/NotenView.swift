import SwiftUI

/// Modul Noten mit Notenverwaltung, Zeugniserstellung und Qualimodus (Inhalte folgen).
struct NotenModulView: View {
    enum Teil: String, CaseIterable, Identifiable {
        case verwaltung = "Notenverwaltung", zeugnis = "Zeugniserstellung", quali = "Qualimodus"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .verwaltung: return "list.number"
            case .zeugnis: return "doc.text"
            case .quali: return "graduationcap"
            }
        }
        var hinweis: String {
            switch self {
            case .verwaltung: return "Noten je Klasse und Fach eintragen, mit Gewichtung (Probe 2- oder 3-fach, Kurzprobe und Mündlich 1-fach, Sonstiges 0,5-fach)."
            case .zeugnis: return "Zeugnistexte nach den Zeugnisvorgaben der JPW erstellen."
            case .quali: return "Qualimodus für die 9. Jahrgangsstufe."
            }
        }
    }
    @AppStorage("v2.notenTeil") private var teil: Teil = .verwaltung

    var body: some View {
        ContentUnavailableView(teil.rawValue, systemImage: teil.symbol,
                               description: Text(teil.hinweis + "\nDieser Bereich wird als Nächstes gebaut."))
            .navigationTitle("Noten")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Bereich", selection: $teil) {
                        ForEach(Teil.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }
    }
}
