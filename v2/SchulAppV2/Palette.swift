import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Gedeckte Farben (Designvorschlag 2): Modulsymbole im Dock, Kacheltitel auf „Heute“, warmer Hintergrund.
enum Palette {
    static let grund = Color(hell: 0xF3F2EF, dunkel: 0x1C1C1E)
    static let kachel = Color(hell: 0xFFFFFF, dunkel: 0x2C2C2E)

    // Gedeckte, dunkle Töne in der Welt des App-Icons (dunkles Petrol #1B3638).
    // Hell = kräftig-dunkel für helles Erscheinungsbild, dunkel = aufgehellt für den Dunkelmodus.
    static let ocker = Color(hell: 0x8A6A3E, dunkel: 0xC9A877)
    static let graublau = Color(hell: 0x3E5468, dunkel: 0x8EA6BC)
    static let petrol = Color(hell: 0x24524F, dunkel: 0x6FB3AE)
    static let salbei = Color(hell: 0x4E6650, dunkel: 0x9DB59F)
    static let gruen = Color(hell: 0x2E4F42, dunkel: 0x7FAE98)
    static let flieder = Color(hell: 0x5E5068, dunkel: 0xB3A3C0)
    static let indigo = Color(hell: 0x45466A, dunkel: 0xA0A2CC)
    static let altrosa = Color(hell: 0x7A4F58, dunkel: 0xCC9DA7)
    static let terrakotta = Color(hell: 0x8A4A43, dunkel: 0xD69A90)
    static let senf = Color(hell: 0x7A6A33, dunkel: 0xC9B776)
    static let blau = Color(hell: 0x2F4A66, dunkel: 0x86A6C6)
    static let himmel = Color(hell: 0x3B6178, dunkel: 0x8DB5CC)
    static let kupfer = Color(hell: 0x80592E, dunkel: 0xCFA172)
    static let grau = Color(hell: 0x5F6366, dunkel: 0xA3A6A9)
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
