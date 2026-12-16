import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Design der App (Eigenschaften → Design). Ändert Farben, Akzentfarbe und Schrift, nicht den Aufbau.
enum Stil: String, CaseIterable, Identifiable {
    case pult, zirkus, retro, candlelight
    static let schluessel = "v2.stil"
    var id: String { rawValue }

    static var aktuell: Stil {
        Stil(rawValue: UserDefaults.standard.string(forKey: schluessel) ?? "") ?? .pult
    }

    var name: String {
        switch self {
        case .pult: return "Pult"
        case .zirkus: return "Zirkus"
        case .retro: return "Retro"
        case .candlelight: return "Candlelight"
        }
    }

    var beschreibung: String {
        switch self {
        case .pult: return "Gedeckte Farben, dunkles Petrol – das bisherige Design."
        case .zirkus: return "Mehr und kräftigere Farben."
        case .retro: return "Schwarz, Weiß und Grau – sehr minimalistisch, Schreibmaschinenschrift."
        case .candlelight: return "Beige Töne, verschnörkelte Überschriften, Serifenschrift."
        }
    }

    /// Akzentfarbe (Knöpfe, Auswahl). nil = AccentColor aus dem Asset-Katalog.
    var tint: Color? {
        switch self {
        case .pult: return nil
        case .zirkus: return Color(hell: 0xE6194B, dunkel: 0xFF5A7A)
        case .retro: return Color(hell: 0x111111, dunkel: 0xEEEEEE)
        case .candlelight: return Color(hell: 0x9B5F4A, dunkel: 0xD9A48F)
        }
    }

    var schrift: Font.Design {
        switch self {
        case .pult, .zirkus: return .default
        case .retro: return .monospaced
        case .candlelight: return .serif
        }
    }

    /// Schrift für große Überschriften (Modultitel, „Heute“).
    func titel(_ groesse: CGFloat = 34) -> Font {
        switch self {
        case .candlelight: return .custom("SnellRoundhand-Bold", size: groesse * 1.15)
        case .retro: return .system(size: groesse, weight: .bold, design: .monospaced)
        case .pult, .zirkus: return .system(size: groesse, weight: .bold)
        }
    }

    /// Farbwerte (hell, dunkel) je Stil.
    struct Farben {
        var grund, kachel, ocker, graublau, petrol, salbei, gruen, flieder, indigo, altrosa,
            terrakotta, senf, blau, himmel, kupfer, grau: (UInt32, UInt32)
    }

    var farben: Farben {
        switch self {
        case .pult:
            return Farben(grund: (0xF3F2EF, 0x1C1C1E), kachel: (0xFFFFFF, 0x2C2C2E),
                          ocker: (0x8A6A3E, 0xC9A877), graublau: (0x3E5468, 0x8EA6BC), petrol: (0x24524F, 0x6FB3AE),
                          salbei: (0x4E6650, 0x9DB59F), gruen: (0x2E4F42, 0x7FAE98), flieder: (0x5E5068, 0xB3A3C0),
                          indigo: (0x45466A, 0xA0A2CC), altrosa: (0x7A4F58, 0xCC9DA7), terrakotta: (0x8A4A43, 0xD69A90),
                          senf: (0x7A6A33, 0xC9B776), blau: (0x2F4A66, 0x86A6C6), himmel: (0x3B6178, 0x8DB5CC),
                          kupfer: (0x80592E, 0xCFA172), grau: (0x5F6366, 0xA3A6A9))
        case .zirkus:
            return Farben(grund: (0xFFF6E5, 0x1A1424), kachel: (0xFFFFFF, 0x2A2236),
                          ocker: (0xFF8A00, 0xFFA94D), graublau: (0x1E6BFF, 0x5C95FF), petrol: (0x00A8A8, 0x33D1D1),
                          salbei: (0x1FAA59, 0x4CD787), gruen: (0x009E60, 0x2ED198), flieder: (0x9B3DDB, 0xC27CF2),
                          indigo: (0x5B3FE0, 0x8F7BFF), altrosa: (0xFF2E7E, 0xFF6FA6), terrakotta: (0xE6194B, 0xFF5A7A),
                          senf: (0xE5A800, 0xFFCC33), blau: (0x0077E6, 0x4DA6FF), himmel: (0x00A3E0, 0x4DCBFF),
                          kupfer: (0xF26B1D, 0xFF9A5C), grau: (0x6E6A80, 0xA9A5BB))
        case .retro:
            return Farben(grund: (0xFFFFFF, 0x000000), kachel: (0xF2F2F2, 0x1A1A1A),
                          ocker: (0x1A1A1A, 0xE6E6E6), graublau: (0x1A1A1A, 0xE6E6E6), petrol: (0x1A1A1A, 0xE6E6E6),
                          salbei: (0x333333, 0xCCCCCC), gruen: (0x1A1A1A, 0xE6E6E6), flieder: (0x1A1A1A, 0xE6E6E6),
                          indigo: (0x1A1A1A, 0xE6E6E6), altrosa: (0x1A1A1A, 0xE6E6E6), terrakotta: (0x000000, 0xFFFFFF),
                          senf: (0x1A1A1A, 0xE6E6E6), blau: (0x1A1A1A, 0xE6E6E6), himmel: (0x1A1A1A, 0xE6E6E6),
                          kupfer: (0x707070, 0x9A9A9A), grau: (0x8A8A8A, 0x777777))
        case .candlelight:
            return Farben(grund: (0xF4EBDD, 0x211B16), kachel: (0xFFFAF2, 0x2F2721),
                          ocker: (0xB08A5B, 0xD4B48C), graublau: (0x8F7F76, 0xBBA99E), petrol: (0x7E6B5E, 0xB09C8E),
                          salbei: (0x8C8A68, 0xBCB98F), gruen: (0x7F7A55, 0xB0AA80), flieder: (0xA48799, 0xCDB3C3),
                          indigo: (0x8A7A8E, 0xB9A8BD), altrosa: (0xB97F86, 0xDDA9AF), terrakotta: (0xA3543E, 0xD98E78),
                          senf: (0xB59D63, 0xD8C38E), blau: (0x8B7B79, 0xBBAAA7), himmel: (0xA39282, 0xCBBBAA),
                          kupfer: (0x9C6B42, 0xD1A27A), grau: (0x9C8F80, 0xB5A898))
        }
    }

    /// Navigationstitel (große und kleine) im Stil, iPad. Gilt für Leisten, die danach entstehen.
    @MainActor func leistenSchriftSetzen() {
        #if os(iOS)
        let nav = UINavigationBar.appearance()
        switch self {
        case .candlelight:
            nav.largeTitleTextAttributes = [.font: UIFont(name: "SnellRoundhand-Bold", size: 40) ?? .systemFont(ofSize: 34, weight: .bold)]
            nav.titleTextAttributes = [.font: UIFont(descriptor: UIFont.systemFont(ofSize: 17, weight: .semibold).fontDescriptor.withDesign(.serif)!, size: 17)]
        case .retro:
            nav.largeTitleTextAttributes = [.font: UIFont.monospacedSystemFont(ofSize: 32, weight: .bold)]
            nav.titleTextAttributes = [.font: UIFont.monospacedSystemFont(ofSize: 17, weight: .semibold)]
        case .pult, .zirkus:
            nav.largeTitleTextAttributes = nil
            nav.titleTextAttributes = nil
        }
        #endif
    }
}

extension View {
    /// Wendet das gewählte Design an (Akzentfarbe, Schrift). Bei Wechsel wird die Oberfläche neu aufgebaut.
    func mitStil(_ stil: Stil) -> some View {
        stil.leistenSchriftSetzen()
        return self
            .tint(stil.tint)
            .fontDesign(stil.schrift)
            .id(stil)
    }
}

/// Eigenschaften: Design wählen.
struct StilWahl: View {
    @AppStorage(Stil.schluessel) private var stil: Stil = .pult

    var body: some View {
        Section {
            Picker("Design", selection: $stil) {
                ForEach(Stil.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Design")
        } footer: {
            Text(stil.beschreibung)
        }
    }
}
