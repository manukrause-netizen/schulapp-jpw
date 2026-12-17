import SwiftUI

/// Design des Schülerhefts (Einstellungen → Design). Ändert Farben und Schrift, nicht den Aufbau.
enum HeftStil: String, CaseIterable, Identifiable {
    case fokus, anime, neon
    static let schluessel = "heft.stil"
    var id: String { rawValue }

    static var aktuell: HeftStil {
        HeftStil(rawValue: UserDefaults.standard.string(forKey: schluessel) ?? "") ?? .fokus
    }

    var name: String {
        switch self {
        case .fokus: return "Fokus"
        case .anime: return "Anime"
        case .neon: return "Neon City"
        }
    }

    var beschreibung: String {
        switch self {
        case .fokus: return "Ruhig und klar in Dunkelblau – der Standard."
        case .anime: return "Pastell in Kirschblütenrosa und Flieder, runde Schrift, verspielte Kacheln."
        case .neon: return "Nacht am Strand der 80er: Neonpink, Türkis und Sonnenuntergang auf Dunkelviolett."
        }
    }

    /// Erzwingt hell oder dunkel; nil = wie das Gerät.
    var farbschema: ColorScheme? {
        switch self {
        case .fokus: return nil
        case .anime: return .light
        case .neon: return .dark
        }
    }

    var tint: Color? {
        switch self {
        case .fokus: return nil
        case .anime: return Color(hex: 0xE5468C)
        case .neon: return Color(hex: 0x00E5FF)
        }
    }

    var schrift: Font.Design {
        switch self {
        case .fokus: return .default
        case .anime: return .rounded
        case .neon: return .default
        }
    }

    /// Große Überschrift (Begrüßung, Titel).
    var titel: Font {
        switch self {
        case .fokus: return .largeTitle.bold()
        case .anime: return .system(.largeTitle, design: .rounded, weight: .heavy)
        case .neon: return .system(.largeTitle, design: .default, weight: .black).italic()
        }
    }

    /// Farbe bzw. Verlauf der großen Überschrift.
    var titelFarbe: AnyShapeStyle {
        switch self {
        case .fokus: return AnyShapeStyle(Color.primary)
        case .anime: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xE5468C), Color(hex: 0x8B5CF6)],
                                                         startPoint: .leading, endPoint: .trailing))
        case .neon: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFF2E97), Color(hex: 0xFF8A3D)],
                                                        startPoint: .leading, endPoint: .trailing))
        }
    }

    /// Hintergrund der Seiten.
    var grund: AnyShapeStyle {
        switch self {
        case .fokus: return AnyShapeStyle(Color(.systemGroupedBackground))
        case .anime: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFF0F6), Color(hex: 0xEFE9FF)],
                                                         startPoint: .top, endPoint: .bottom))
        case .neon: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x1A0B2E), Color(hex: 0x2B1055), Color(hex: 0x3D1458)],
                                                        startPoint: .top, endPoint: .bottom))
        }
    }

    /// Fläche der Kacheln.
    var kachel: Color {
        switch self {
        case .fokus: return Color(.secondarySystemGroupedBackground)
        case .anime: return Color.white.opacity(0.92)
        case .neon: return Color(hex: 0x24123F)
        }
    }

    /// Rand der Kacheln (nil = keiner).
    var rand: Color? {
        switch self {
        case .fokus: return nil
        case .anime: return Color(hex: 0xF7B6D2)
        case .neon: return Color(hex: 0xFF2E97)
        }
    }

    /// Fläche der Leiste links (iPad).
    var leiste: AnyShapeStyle {
        switch self {
        case .fokus: return AnyShapeStyle(Color(hex: 0x22324F))
        case .anime: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFF7EB6), Color(hex: 0xA78BFA)],
                                                         startPoint: .top, endPoint: .bottom))
        case .neon: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFF2E97), Color(hex: 0xFF8A3D), Color(hex: 0xFFD23F)],
                                                        startPoint: .top, endPoint: .bottom))
        }
    }

    /// Schrift auf dem gewählten Knopf der Leiste.
    var leisteAktiv: Color {
        switch self {
        case .fokus: return Color(hex: 0x22324F)
        case .anime: return Color(hex: 0xC2185B)
        case .neon: return Color(hex: 0x2B1055)
        }
    }
}

extension View {
    /// Kachel-Hintergrund im gewählten Design (Fläche, Rand, bei Neon ein leichtes Leuchten).
    func kachelHintergrund(_ radius: CGFloat) -> some View {
        let s = HeftStil.aktuell
        let form = RoundedRectangle(cornerRadius: s == .anime ? radius + 6 : radius, style: .continuous)
        return self
            .background(form.fill(s.kachel))
            .overlay { if let r = s.rand { form.strokeBorder(r.opacity(s == .neon ? 0.9 : 1), lineWidth: s == .neon ? 1.5 : 2) } }
            .shadow(color: s == .neon ? Color(hex: 0xFF2E97).opacity(0.35) : (s == .anime ? Color(hex: 0xE5468C).opacity(0.12) : .clear),
                    radius: s == .fokus ? 0 : 10, y: s == .anime ? 4 : 0)
    }

    /// Wendet das gewählte Design auf die ganze App an.
    func mitHeftStil(_ s: HeftStil) -> some View {
        self
            .tint(s.tint)
            .fontDesign(s.schrift)
            .preferredColorScheme(s.farbschema)
            .id(s)
    }
}

/// Einstellungen: Design wählen.
struct HeftStilWahl: View {
    @AppStorage(HeftStil.schluessel) private var stil: HeftStil = .fokus

    var body: some View {
        Section {
            Picker("Design", selection: $stil) {
                ForEach(HeftStil.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Design")
        } footer: {
            Text(stil.beschreibung)
        }
    }
}
