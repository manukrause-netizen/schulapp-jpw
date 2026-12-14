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

    static let ocker = Color(hex: 0xC08A4A)
    static let graublau = Color(hex: 0x5B7A99)
    static let petrol = Color(hex: 0x5E8C8A)
    static let salbei = Color(hex: 0x6F8F6A)
    static let gruen = Color(hex: 0x3D6B55)
    static let flieder = Color(hex: 0x8C7399)
    static let indigo = Color(hex: 0x6E6A99)
    static let altrosa = Color(hex: 0xA86B78)
    static let terrakotta = Color(hex: 0xB0605A)
    static let senf = Color(hex: 0xA88A3E)
    static let blau = Color(hex: 0x4F6F8F)
    static let himmel = Color(hex: 0x5A8AA8)
    static let kupfer = Color(hex: 0xB07A3A)
    static let grau = Color(hex: 0x7C7C80)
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
