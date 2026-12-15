import SwiftUI
import UIKit

/// Gedeckte Farben passend zum App-Icon (dunkles Blau #22324F).
/// Hell = dunkler Ton für helles Erscheinungsbild, dunkel = aufgehellt für den Dunkelmodus.
enum Palette {
    static let blau = Color(hell: 0x2F4A80, dunkel: 0x86A6E0)
    static let ocker = Color(hell: 0x8A6A3E, dunkel: 0xC9A877)
    static let salbei = Color(hell: 0x4E6650, dunkel: 0x9DB59F)
    static let senf = Color(hell: 0x7A6A33, dunkel: 0xC9B776)
    static let altrosa = Color(hell: 0x7A4F58, dunkel: 0xCC9DA7)
    static let terrakotta = Color(hell: 0x8A4A43, dunkel: 0xD69A90)
    static let flieder = Color(hell: 0x5E5068, dunkel: 0xB3A3C0)
    static let petrol = Color(hell: 0x24524F, dunkel: 0x6FB3AE)
    static let graublau = Color(hell: 0x3E5468, dunkel: 0x8EA6BC)
    static let gruen = Color(hell: 0x2E4F42, dunkel: 0x7FAE98)
    static let kupfer = Color(hell: 0x80592E, dunkel: 0xCFA172)
    static let himmel = Color(hell: 0x3B6178, dunkel: 0x8DB5CC)
    static let indigo = Color(hell: 0x45466A, dunkel: 0xA0A2CC)
    static let braun = Color(hell: 0x6B5244, dunkel: 0xBFA494)
    /// Schriftfarbe des App-Icons (fast weiß), für Symbole auf den dunklen Flächen.
    static let symbolWeiss = Color(hex: 0xF5F5F2)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// Farbe, die sich dem hellen bzw. dunklen Erscheinungsbild anpasst.
    init(hell: UInt32, dunkel: UInt32) {
        func k(_ h: UInt32) -> UIColor {
            UIColor(red: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255,
                    blue: CGFloat(h & 0xFF) / 255, alpha: 1)
        }
        let a = k(hell), b = k(dunkel)
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? b : a })
    }
}
