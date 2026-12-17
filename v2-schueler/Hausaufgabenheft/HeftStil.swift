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
        case .anime: return "Manga-Look: Kacheln wie Comic-Panels mit schwarzem Rand, Rasterpunkte, Kirschblüten und Glitzer."
        case .neon: return "Gangster-Retro der 80er: Sonnenuntergang mit Gitter, Neonpink und Türkis, fette kursive Großbuchstaben."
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
        case .neon: return .custom("Futura-CondensedExtraBold", size: 46, relativeTo: .largeTitle)
        }
    }

    /// Überschrift einer Kachel.
    var kachelTitel: Font {
        switch self {
        case .fokus: return .headline
        case .anime: return .system(.headline, design: .rounded, weight: .heavy)
        case .neon: return .custom("Futura-CondensedExtraBold", size: 20, relativeTo: .headline)
        }
    }

    /// Kachel-Titel in Großbuchstaben (Neon City).
    var titelGross: Bool { self == .neon }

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
        case .anime: return Color.white
        case .neon: return Color(hex: 0x24123F)
        }
    }

    /// Rand der Kacheln (nil = keiner).
    var rand: Color? {
        switch self {
        case .fokus: return nil
        case .anime: return Color(hex: 0x1B1B2F)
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
    /// Kachel-Hintergrund im gewählten Design: Anime = Comic-Panel (schwarzer Rand, harter rosa Schatten),
    /// Neon = dunkle Fläche mit leuchtendem Rand.
    func kachelHintergrund(_ radius: CGFloat) -> some View {
        let s = HeftStil.aktuell
        let r = s == .anime ? 14 : radius
        let form = RoundedRectangle(cornerRadius: r, style: .continuous)
        return self
            .background {
                ZStack {
                    if s == .anime { form.fill(Color(hex: 0xFF7EB6)).offset(x: 6, y: 6) }
                    form.fill(s.kachel)
                    if s == .neon {
                        form.fill(LinearGradient(colors: [Color(hex: 0xFF2E97).opacity(0.10), .clear, Color(hex: 0x00E5FF).opacity(0.10)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
                }
            }
            .overlay {
                if s == .anime { form.strokeBorder(Color(hex: 0x1B1B2F), lineWidth: 2.5) }
                if s == .neon {
                    form.strokeBorder(LinearGradient(colors: [Color(hex: 0xFF2E97), Color(hex: 0x00E5FF)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2)
                }
            }
            .shadow(color: s == .neon ? Color(hex: 0xFF2E97).opacity(0.45) : .clear, radius: s == .neon ? 14 : 0)
    }

    /// Seitenhintergrund im gewählten Design (mit Muster bei Anime und Neon City).
    func heftHintergrund() -> some View {
        background { HeftHintergrund().ignoresSafeArea() }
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

/// Hintergrund der Seiten: Fokus schlicht; Anime mit Rasterpunkten, Kirschblüten und Glitzer;
/// Neon City mit Sonnenuntergang, Streifen-Sonne und Gitter am Horizont.
struct HeftHintergrund: View {
    var body: some View {
        switch HeftStil.aktuell {
        case .fokus:
            Color(.systemGroupedBackground)
        case .anime:
            ZStack {
                LinearGradient(colors: [Color(hex: 0xFFF0F6), Color(hex: 0xEFE9FF)], startPoint: .top, endPoint: .bottom)
                Canvas { c, g in
                    // Rasterpunkte wie im Manga, oben rechts dichter.
                    let schritt: CGFloat = 14
                    var y: CGFloat = 0
                    while y < g.height * 0.45 {
                        var x = g.width * 0.45
                        while x < g.width {
                            let staerke = (x - g.width * 0.45) / (g.width * 0.55) * (1 - y / (g.height * 0.45))
                            let d = 1 + 3.2 * staerke
                            c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(Color(hex: 0xE5468C).opacity(0.22)))
                            x += schritt
                        }
                        y += schritt
                    }
                    // Kirschblütenblätter
                    for i in 0..<18 {
                        let px = CGFloat((i * 137) % 100) / 100 * g.width
                        let py = CGFloat((i * 61 + 23) % 100) / 100 * g.height
                        var t = CGAffineTransform(translationX: px, y: py).rotated(by: CGFloat(i) * 0.7)
                        let blatt = Path(ellipseIn: CGRect(x: -7, y: -4, width: 14, height: 8)).applying(t)
                        c.fill(blatt, with: .color(Color(hex: 0xFF9EC7).opacity(0.55)))
                        t = .identity
                    }
                }
                // Glitzer
                GeometryReader { g in
                    ForEach(0..<7, id: \.self) { i in
                        Image(systemName: "sparkle")
                            .font(.system(size: CGFloat(12 + (i * 7) % 16), weight: .bold))
                            .foregroundStyle(i % 2 == 0 ? Color(hex: 0xFFC94D) : Color(hex: 0xA78BFA))
                            .position(x: g.size.width * CGFloat([0.08, 0.9, 0.3, 0.7, 0.15, 0.55, 0.95][i]),
                                      y: g.size.height * CGFloat([0.12, 0.08, 0.92, 0.6, 0.5, 0.85, 0.4][i]))
                            .opacity(0.8)
                    }
                }
            }
        case .neon:
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                let horizont = h * 0.72
                ZStack(alignment: .topLeading) {
                    LinearGradient(colors: [Color(hex: 0x140726), Color(hex: 0x3B0F5C), Color(hex: 0xA3165F), Color(hex: 0xFF6B3D)],
                                   startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.72))
                    // Sterne
                    Canvas { c, _ in
                        for i in 0..<40 {
                            let x = CGFloat((i * 89) % 100) / 100 * w
                            let y = CGFloat((i * 37 + 11) % 100) / 100 * horizont * 0.6
                            c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)), with: .color(.white.opacity(0.6)))
                        }
                    }
                    // Sonne mit Streifen
                    let d = min(w, h) * 0.42
                    Circle()
                        .fill(LinearGradient(colors: [Color(hex: 0xFFD23F), Color(hex: 0xFF2E97)], startPoint: .top, endPoint: .bottom))
                        .frame(width: d, height: d)
                        .mask {
                            VStack(spacing: 0) {
                                Rectangle().frame(height: d * 0.5)
                                ForEach(0..<6, id: \.self) { i in
                                    Rectangle().frame(height: d * 0.5 / 6 - CGFloat(i + 1) * 1.6)
                                    Color.clear.frame(height: CGFloat(i + 1) * 1.6)
                                }
                            }
                        }
                        .shadow(color: Color(hex: 0xFF2E97).opacity(0.7), radius: 30)
                        .position(x: w * 0.78, y: horizont - d * 0.32)
                    // Boden mit Gitter
                    Rectangle().fill(Color(hex: 0x12051F))
                        .frame(width: w, height: h - horizont)
                        .offset(y: horizont)
                    Canvas { c, _ in
                        var p = Path()
                        let mitte = w / 2
                        for i in -14...14 {
                            p.move(to: CGPoint(x: mitte + CGFloat(i) * 18, y: horizont))
                            p.addLine(to: CGPoint(x: mitte + CGFloat(i) * 160, y: h))
                        }
                        var y = horizont, abstand: CGFloat = 6
                        while y < h { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: w, y: y)); y += abstand; abstand *= 1.35 }
                        c.stroke(p, with: .color(Color(hex: 0x00E5FF).opacity(0.55)), lineWidth: 1.2)
                    }
                    Rectangle().fill(Color(hex: 0xFF2E97)).frame(width: w, height: 2).offset(y: horizont)
                        .shadow(color: Color(hex: 0xFF2E97), radius: 8)
                }
            }
        }
    }
}
