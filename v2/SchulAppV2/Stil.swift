import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Design der App (Eigenschaften → Design). Ändert Farben, Akzentfarbe und Schrift, nicht den Aufbau.
enum Stil: String, CaseIterable, Identifiable {
    case pult, fokus, zirkus, retro, candlelight
    static let schluessel = "v2.stil"
    var id: String { rawValue }

    /// Pult in drei Varianten (Entwurf, Manu 17.12.): a = Klassisch bunt, b = Holzpult, c = Kreidetafel.
    static let variantenSchluessel = "v2.pultVariante"
    static var pultVariante: String { UserDefaults.standard.string(forKey: variantenSchluessel) ?? "a" }

    static var aktuell: Stil {
        Stil(rawValue: UserDefaults.standard.string(forKey: schluessel) ?? "") ?? .fokus
    }

    var name: String {
        switch self {
        case .pult: return "Pult"
        case .fokus: return "Fokus"
        case .zirkus: return "Zirkus"
        case .retro: return "Retro"
        case .candlelight: return "Candlelight"
        }
    }

    var beschreibung: String {
        switch self {
        case .pult:
            switch Stil.pultVariante {
            case "b": return "Holzpult: Nussbaum mit Maserung, Messing, Karteikarten und Serifenschrift."
            case "c": return "Kreidetafel: Schiefer mit Kreidestaub im Holzrahmen, Kreideschrift, mit Kreide umrandete Kacheln."
            default: return "Klassisch: das bisherige Lehrerpult mit farbigen Plättchen für Orte und Kacheln."
            }
        case .fokus: return "Eine Farbe, ein Fokus: ruhige Module, oben auf „Heute“ immer das, was jetzt dran ist."
        case .zirkus: return "Knallbunt: jeder Ort hat seine Farbe, farbige Kacheln, Jetzt-Karte im Farbverlauf."
        case .retro: return "Schwarz, Weiß und Grau mit Schreibmaschinenschrift – wie früher am Computer."
        case .candlelight: return "Romantisch: Rosé, Puder und Roségold, verschnörkelte Schrift, zarte Ranken und Herzen."
        }
    }

    /// Akzentfarbe (Knöpfe, Auswahl). nil = AccentColor aus dem Asset-Katalog.
    var tint: Color? {
        switch self {
        case .pult:
            switch Stil.pultVariante {
            case "b": return Color(hell: 0x8A5A2B, dunkel: 0xD9A66B)
            case "c": return Color(hell: 0x2F6B4F, dunkel: 0x8FD1AE)
            default: return nil
            }
        case .fokus: return Color(hell: 0x1F5C57, dunkel: 0x6FC2BA)
        case .zirkus: return Color(hell: 0xFF2D55, dunkel: 0xFF375F)
        case .retro: return Color(hell: 0x000000, dunkel: 0xFFFFFF)
        case .candlelight: return Color(hell: 0xB56F86, dunkel: 0xE3A2B8)
        }
    }

    var schrift: Font.Design {
        switch self {
        case .pult, .fokus, .zirkus: return .default   // SF Pro wie in Apples Vorlage
        case .retro: return .monospaced                 // Retroschrift (Wunsch Manu)
        case .candlelight: return .serif                // New York
        }
    }

    /// Schrift für große Überschriften (Modultitel, „Heute“).
    func titel(_ groesse: CGFloat = 34) -> Font {
        switch self {
        case .candlelight: return .custom("SnellRoundhand-Bold", size: groesse * 1.15)
        case .retro: return .custom("AmericanTypewriter-Bold", size: groesse)
        case .zirkus: return .system(size: groesse, weight: .heavy, design: .rounded)
        case .pult:
            switch Stil.pultVariante {
            case "b": return .system(size: groesse, weight: .bold, design: .serif)
            case "c": return .custom("ChalkboardSE-Bold", size: groesse)
            default: return .system(size: groesse, weight: .bold)
            }
        case .fokus: return .system(size: groesse, weight: .bold)
        }
    }

    /// Farbwerte (hell, dunkel) je Stil.
    struct Farben {
        var grund, kachel, ocker, graublau, petrol, salbei, gruen, flieder, indigo, altrosa,
            terrakotta, senf, blau, himmel, kupfer, grau: (UInt32, UInt32)
    }

    var farben: Farben {
        switch self {
        case .pult where Stil.pultVariante == "b":
            // Holzpult: Cremepapier, Nussbaum, Messing.
            return Farben(grund: (0xF4EDE1, 0x1C1712), kachel: (0xFFFCF6, 0x2A231C),
                          ocker: (0x8A5A2B, 0xD9A66B), graublau: (0x5B4636, 0xB89E86), petrol: (0x3E5A4C, 0x8FB3A1),
                          salbei: (0x6B6B3E, 0xB5B583), gruen: (0x3E5A4C, 0x8FB3A1), flieder: (0x6E4E5C, 0xC2A0AF),
                          indigo: (0x4A4660, 0xA9A4C4), altrosa: (0x8A4E4E, 0xD59C9C), terrakotta: (0xA0442C, 0xE08A70),
                          senf: (0xA07B2E, 0xDDBA6E), blau: (0x3F566B, 0x96AFC6), himmel: (0x4F6F7F, 0x9EC0CF),
                          kupfer: (0x9A5B2E, 0xD99B6A), grau: (0x7A6E62, 0xAFA396))
        case .pult where Stil.pultVariante == "c":
            // Kreidetafel: Schiefergrün, Kreideweiß, Kreidefarben.
            return Farben(grund: (0xEEF0EA, 0x111814), kachel: (0xFFFFFF, 0x1C2620),
                          ocker: (0xC8962E, 0xF0C76A), graublau: (0x4D6A7A, 0x9CC1D4), petrol: (0x2F6B4F, 0x8FD1AE),
                          salbei: (0x4F7A55, 0x9FD0A6), gruen: (0x2F6B4F, 0x8FD1AE), flieder: (0x7A5A8C, 0xC9A8DB),
                          indigo: (0x4B5890, 0xA9B4EA), altrosa: (0xB0566E, 0xF0A0B6), terrakotta: (0xB4463A, 0xF2897E),
                          senf: (0xB8962E, 0xEAD27A), blau: (0x3A6E9E, 0x8EC2F0), himmel: (0x3F8AA0, 0x8FD6EA),
                          kupfer: (0x9A6A3E, 0xD9A877), grau: (0x6C7670, 0xA8B2AC))
        case .pult:
            return Farben(grund: (0xF3F2EF, 0x1C1C1E), kachel: (0xFFFFFF, 0x2C2C2E),
                          ocker: (0x8A6A3E, 0xC9A877), graublau: (0x3E5468, 0x8EA6BC), petrol: (0x24524F, 0x6FB3AE),
                          salbei: (0x4E6650, 0x9DB59F), gruen: (0x2E4F42, 0x7FAE98), flieder: (0x5E5068, 0xB3A3C0),
                          indigo: (0x45466A, 0xA0A2CC), altrosa: (0x7A4F58, 0xCC9DA7), terrakotta: (0x8A4A43, 0xD69A90),
                          senf: (0x7A6A33, 0xC9B776), blau: (0x2F4A66, 0x86A6C6), himmel: (0x3B6178, 0x8DB5CC),
                          kupfer: (0x80592E, 0xCFA172), grau: (0x5F6366, 0xA3A6A9))
        case .fokus:
            // Eine Farbe: alle Module im selben Petrol, Rot nur für Warnungen, Kupfer nur für Förderkürzel.
            let p: (UInt32, UInt32) = (0x1F5C57, 0x6FC2BA)
            return Farben(grund: (0xF2F2F7, 0x000000), kachel: (0xFFFFFF, 0x1C1C1E),
                          ocker: p, graublau: p, petrol: p, salbei: p, gruen: p, flieder: p, indigo: p, altrosa: p,
                          terrakotta: (0xC4382F, 0xFF6B60), senf: p, blau: p, himmel: p,
                          kupfer: (0x8A6A3E, 0xC9A877), grau: (0x8E8E93, 0x8E8E93))
        case .zirkus:
            // Apples Systemfarben aus der Vorlage „iOS and iPadOS 27“ (Figma), hell / dunkel, satt als Flächen.
            return Farben(grund: (0xFFF4E6, 0x14101C), kachel: (0xFFFFFF, 0x241E30),
                          ocker: (0xFF8D28, 0xFF9230), graublau: (0x0088FF, 0x0091FF), petrol: (0x00C3D0, 0x00D2E0),
                          salbei: (0x34C759, 0x30D158), gruen: (0x00C8B3, 0x00DAC3), flieder: (0xCB30E0, 0xDB34F2),
                          indigo: (0x6155F5, 0x6D7CFF), altrosa: (0xFF2D55, 0xFF375F), terrakotta: (0xFF383C, 0xFF4245),
                          senf: (0xFFCC00, 0xFFD600), blau: (0x0088FF, 0x0091FF), himmel: (0x00C0E8, 0x3CD3FE),
                          kupfer: (0xAC7F5E, 0xB78A66), grau: (0x8E8E93, 0x8E8E93))
        case .retro:
            // Nur Schwarz, Weiß und Apples Grautöne (Vorlage iOS 27): #8E8E93, #48484A, #3A3A3C …
            return Farben(grund: (0xD8D8DC, 0x000000), kachel: (0xFFFFFF, 0x1C1C1E),
                          ocker: (0x000000, 0xFFFFFF), graublau: (0x3A3A3C, 0xAEAEB2), petrol: (0x000000, 0xFFFFFF),
                          salbei: (0x48484A, 0xAEAEB2), gruen: (0x000000, 0xFFFFFF), flieder: (0x3A3A3C, 0xAEAEB2),
                          indigo: (0x000000, 0xFFFFFF), altrosa: (0x3A3A3C, 0xAEAEB2), terrakotta: (0x000000, 0xFFFFFF),
                          senf: (0x48484A, 0xAEAEB2), blau: (0x000000, 0xFFFFFF), himmel: (0x3A3A3C, 0xAEAEB2),
                          kupfer: (0x8E8E93, 0x8E8E93), grau: (0x8E8E93, 0x48484A))
        case .candlelight:
            // Romantisch: Rosé, Puder, Altrosa, Mauve und Roségold (Wunsch Manu: romantischer, femininer).
            return Farben(grund: (0xFBF0F0, 0x1E1418), kachel: (0xFFFAF9, 0x2C1F25),
                          ocker: (0xC9A15B, 0xE0BF85), graublau: (0x9C7B95, 0xC8A9C1), petrol: (0xB56F86, 0xE3A2B8),
                          salbei: (0xA39486, 0xCBBDAF), gruen: (0x9E8A7E, 0xC9B6A9), flieder: (0xA77FB0, 0xD1AEDA),
                          indigo: (0x8E6E9E, 0xBEA0CC), altrosa: (0xC97B92, 0xEAA9BC), terrakotta: (0xB4505F, 0xE58A97),
                          senf: (0xC9A15B, 0xE0BF85), blau: (0x9C6B8E, 0xCFA1C2), himmel: (0xC497A9, 0xE6BFCE),
                          kupfer: (0xB07A5E, 0xDDA98C), grau: (0xA6939A, 0xC2B0B7))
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
            nav.largeTitleTextAttributes = [.font: UIFont(name: "AmericanTypewriter-Bold", size: 34) ?? .monospacedSystemFont(ofSize: 32, weight: .bold)]
            nav.titleTextAttributes = [.font: UIFont(name: "AmericanTypewriter-Bold", size: 17) ?? .monospacedSystemFont(ofSize: 17, weight: .semibold)]
        case .zirkus:
            nav.largeTitleTextAttributes = [.font: UIFont.systemFont(ofSize: 34, weight: .heavy).mitDesign(.rounded)]
            nav.titleTextAttributes = [.font: UIFont.systemFont(ofSize: 17, weight: .bold).mitDesign(.rounded)]
        case .pult, .fokus:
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
    @AppStorage(Stil.schluessel) private var stil: Stil = .fokus
    @AppStorage(Stil.variantenSchluessel) private var variante = "a"

    var body: some View {
        Section {
            Picker("Design", selection: $stil) {
                ForEach(Stil.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            if stil == .pult {
                Picker("Pult-Variante", selection: $variante) {
                    Text("Klassisch").tag("a")
                    Text("Holzpult").tag("b")
                    Text("Kreidetafel").tag("c")
                }
                .pickerStyle(.segmented)
            }
        } header: {
            Text("Design")
        } footer: {
            Text(stil.beschreibung)
        }
    }
}

#if os(iOS)
extension UIFont {
    func mitDesign(_ d: UIFontDescriptor.SystemDesign) -> UIFont {
        fontDescriptor.withDesign(d).map { UIFont(descriptor: $0, size: pointSize) } ?? self
    }
}
#endif

// MARK: - Bunte und schwarz-weiße Akzente (Zirkus, Retro)

extension Stil {
    /// Zirkus: jeder Ort hat seine eigene kräftige Farbe.
    /// Pult (Klassisch): Ortssymbole als farbige Plättchen wie die bisherigen Modulsymbole.
    var ortPlaettchen: Bool { self == .pult && Stil.pultVariante == "a" }

    /// Gedeckte Plättchenfarbe je Ort (Pult Klassisch).
    func plaettchenFarbe(_ o: Ort) -> Color {
        switch o {
        case .jetzt: return Palette.ocker
        case .unterricht: return Palette.graublau
        case .klassen: return Palette.salbei
        case .schreibtisch: return Palette.flieder
        }
    }

    func ortFarbe(_ o: Ort) -> Color? {
        guard self == .zirkus else { return nil }
        switch o {
        case .jetzt: return Color(hell: 0xFF8D28, dunkel: 0xFF9230)
        case .unterricht: return Color(hell: 0x0088FF, dunkel: 0x0091FF)
        case .klassen: return Color(hell: 0x34C759, dunkel: 0x30D158)
        case .schreibtisch: return Color(hell: 0xCB30E0, dunkel: 0xDB34F2)
        }
    }

    /// Hintergrund der Leiste links. nil = Kachelfarbe.
    var leisteGrund: Color? {
        switch self {
        case .retro: return Color(hell: 0x000000, dunkel: 0x000000)
        case .zirkus: return Color(hell: 0x1C1530, dunkel: 0x0E0A18)
        case .candlelight: return Color(hell: 0x8E5A74, dunkel: 0x4A2E3E)
        case .pult where Stil.pultVariante == "b": return Color(hell: 0x3B2A1E, dunkel: 0x241A12)
        case .pult where Stil.pultVariante == "c": return Color(hell: 0x23332B, dunkel: 0x16211B)
        default: return nil
        }
    }

    /// Hat die Leiste einen dunklen Grund (helle Symbole)?
    var leisteDunkel: Bool { leisteGrund != nil }

    /// Hintergrund der Jetzt-Karte; nil = keine Jetzt-Karte.
    var jetztKarteFlaeche: AnyShapeStyle? {
        switch self {
        case .fokus: return AnyShapeStyle(Color(hex: 0x1F5C57))
        case .zirkus: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFF2D55), Color(hex: 0xFF8D28), Color(hex: 0xFFCC00)],
                                                          startPoint: .topLeading, endPoint: .bottomTrailing))
        case .retro: return AnyShapeStyle(Color.black)
        case .pult where Stil.pultVariante == "b":
            return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x6B4A2F), Color(hex: 0x3B2A1E)], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .pult where Stil.pultVariante == "c":
            return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x2E4538), Color(hex: 0x1F2E26)], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .pult: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x24524F), Color(hex: 0x1B3638)],
                                                        startPoint: .topLeading, endPoint: .bottomTrailing))
        case .candlelight: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xE8A3B5), Color(hex: 0xC97B92), Color(hex: 0x9C6B8E)],
                                                               startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }

    /// Ecken der Kacheln.
    var kachelRadius: CGFloat {
        switch self {
        case .fokus: return 24
        case .zirkus: return 26
        case .retro: return 6
        case .candlelight: return 28
        case .pult where Stil.pultVariante == "b": return 6     // Karteikarten
        case .pult where Stil.pultVariante == "c": return 12
        default: return 20
        }
    }
}
