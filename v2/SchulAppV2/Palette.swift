import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Gedeckte Farben (Designvorschlag 2): Modulsymbole im Dock, Kacheltitel auf „Heute“, warmer Hintergrund.
enum Palette {
    static var grund: Color { farbe(\.grund) }
    static var kachel: Color { farbe(\.kachel) }

    // Gedeckte, dunkle Töne in der Welt des App-Icons (dunkles Petrol #1B3638).
    // Hell = kräftig-dunkel für helles Erscheinungsbild, dunkel = aufgehellt für den Dunkelmodus.
    static var ocker: Color { farbe(\.ocker) }
    static var graublau: Color { farbe(\.graublau) }
    static var petrol: Color { farbe(\.petrol) }
    static var salbei: Color { farbe(\.salbei) }
    static var gruen: Color { farbe(\.gruen) }
    static var flieder: Color { farbe(\.flieder) }
    static var indigo: Color { farbe(\.indigo) }
    static var altrosa: Color { farbe(\.altrosa) }
    static var terrakotta: Color { farbe(\.terrakotta) }
    static var senf: Color { farbe(\.senf) }
    static var blau: Color { farbe(\.blau) }
    static var himmel: Color { farbe(\.himmel) }
    static var kupfer: Color { farbe(\.kupfer) }
    static var grau: Color { farbe(\.grau) }
    /// Farbe aus dem gewählten Design (Eigenschaften → Design).
    private static func farbe(_ k: KeyPath<Stil.Farben, (UInt32, UInt32)>) -> Color {
        let w = Stil.aktuell.farben[keyPath: k]
        return Color(hell: w.0, dunkel: w.1)
    }

    /// Schriftfarbe des App-Icons (fast weiß), für Symbole auf den dunklen Flächen.
    static let symbolWeiss = Color(hex: 0xF5F5F2)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// Farbe, die sich dem hellen bzw. dunklen Erscheinungsbild anpasst.
    init(hell: UInt32, dunkel: UInt32) {
        func k(_ h: UInt32) -> (CGFloat, CGFloat, CGFloat) {
            (CGFloat((h >> 16) & 0xFF) / 255, CGFloat((h >> 8) & 0xFF) / 255, CGFloat(h & 0xFF) / 255)
        }
        let a = k(hell), b = k(dunkel)
        #if os(iOS)
        self.init(uiColor: UIColor { t in
            let c = t.userInterfaceStyle == .dark ? b : a
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
        #else
        self.init(nsColor: NSColor(name: nil) { ap in
            let c = ap.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? b : a
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
        })
        #endif
    }
}

/// Akzentfarbe der Kachel, in der ein Inhalt steht (färbt Symbol und Titel).
private struct KachelFarbeKey: EnvironmentKey { static let defaultValue: Color = .secondary }

extension EnvironmentValues {
    var kachelFarbe: Color {
        get { self[KachelFarbeKey.self] }
        set { self[KachelFarbeKey.self] = newValue }
    }
}
