import SwiftUI

/// Schriftgröße der ganzen App (gilt auf diesem Gerät).
enum Schriftgroesse: Int, CaseIterable, Identifiable {
    case klein, normal, gross, sehrGross, riesig
    var id: Int { rawValue }
    static let schluessel = "v2.schriftgroesse"

    var name: String {
        switch self {
        case .klein: return "Klein"
        case .normal: return "Normal"
        case .gross: return "Groß"
        case .sehrGross: return "Sehr groß"
        case .riesig: return "Riesig"
        }
    }

    /// iPad: Dynamic Type.
    var typ: DynamicTypeSize {
        switch self {
        case .klein: return .medium
        case .normal: return .large
        case .gross: return .xLarge
        case .sehrGross: return .xxLarge
        case .riesig: return .xxxLarge
        }
    }

    /// Mac: Grundschrift in Punkt (macOS kennt kein Dynamic Type).
    var punkte: CGFloat {
        switch self {
        case .klein: return 12
        case .normal: return 13
        case .gross: return 15
        case .sehrGross: return 17
        case .riesig: return 20
        }
    }
}

private struct SchriftgroesseModifier: ViewModifier {
    @AppStorage(Schriftgroesse.schluessel) private var wert = Schriftgroesse.normal.rawValue

    func body(content: Content) -> some View {
        let s = Schriftgroesse(rawValue: wert) ?? .normal
        #if os(macOS)
        content.font(.system(size: s.punkte)).dynamicTypeSize(s.typ)
        #else
        content.dynamicTypeSize(s.typ)
        #endif
    }
}

extension View {
    func schriftgroesse() -> some View { modifier(SchriftgroesseModifier()) }
}

/// Auswahl in den Eigenschaften.
struct SchriftgroesseWahl: View {
    @AppStorage(Schriftgroesse.schluessel) private var wert = Schriftgroesse.normal.rawValue

    var body: some View {
        Section {
            Picker("Schriftgröße", selection: $wert) {
                ForEach(Schriftgroesse.allCases) { Text($0.name).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Schriftgröße")
        } footer: {
            Text("Gilt sofort auf diesem Gerät.")
        }
    }
}
