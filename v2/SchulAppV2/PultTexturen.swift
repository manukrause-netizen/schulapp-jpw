import SwiftUI

/// Oberflächen für die Pult-Varianten Holzpult (b) und Kreidetafel (c).
/// Gezeichnet mit Canvas, festes Zufallsmuster, damit nichts flackert.

private struct Zufall {
    var s: UInt64
    mutating func zahl() -> Double {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return Double((s >> 33) % 10_000) / 10_000
    }
}

/// Nussbaum-Maserung: Grundton mit feinen, leicht gewellten Jahresringen.
struct HolzMaserung: View {
    var grund: Color = Color(hex: 0x5A3D27)
    var hell: Color = Color(hex: 0x8A6240)
    var dunkel: Color = Color(hex: 0x2E1F14)

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(grund))
            var z = Zufall(s: 42)
            let abstand: CGFloat = 5
            var y: CGFloat = -10
            while y < size.height + 10 {
                var p = Path()
                let welle = 2 + z.zahl() * 5
                let phase = z.zahl() * .pi * 2
                let laenge = 120 + z.zahl() * 160
                p.move(to: CGPoint(x: 0, y: y))
                var x: CGFloat = 0
                while x <= size.width {
                    p.addLine(to: CGPoint(x: x, y: y + CGFloat(sin(Double(x) / laenge * .pi * 2 + phase)) * welle))
                    x += 6
                }
                let farbe = z.zahl() > 0.5 ? hell : dunkel
                ctx.stroke(p, with: .color(farbe.opacity(0.18 + z.zahl() * 0.25)), lineWidth: 0.6 + z.zahl() * 1.4)
                y += abstand + CGFloat(z.zahl()) * 6
            }
            // Zwei Astlöcher.
            for i in 0..<2 {
                let r = CGRect(x: size.width * (i == 0 ? 0.72 : 0.18), y: size.height * (i == 0 ? 0.3 : 0.78), width: 26, height: 12)
                ctx.fill(Path(ellipseIn: r), with: .color(dunkel.opacity(0.35)))
                ctx.stroke(Path(ellipseIn: r.insetBy(dx: -5, dy: -3)), with: .color(dunkel.opacity(0.2)), lineWidth: 1)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Schiefertafel mit Kreidestaub und ein paar weggewischten Schlieren.
struct KreideTafelFlaeche: View {
    var grund: Color = Color(hex: 0x2B3D33)

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(grund))
            var z = Zufall(s: 7)
            // Wischspuren.
            for _ in 0..<6 {
                let w = 120 + z.zahl() * 260, h = 30 + z.zahl() * 60
                let r = CGRect(x: z.zahl() * size.width - w / 2, y: z.zahl() * size.height - h / 2, width: w, height: h)
                ctx.fill(Path(ellipseIn: r), with: .color(.white.opacity(0.035)))
            }
            // Kreidestaub.
            let anzahl = Int(size.width * size.height / 140)
            for _ in 0..<min(anzahl, 6000) {
                let r = CGRect(x: z.zahl() * size.width, y: z.zahl() * size.height, width: 1.2, height: 1.2)
                ctx.fill(Path(ellipseIn: r), with: .color(.white.opacity(0.04 + z.zahl() * 0.08)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Holzrahmen um die Kreidetafel (Jetzt-Karte).
struct TafelRahmen: View {
    var radius: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(LinearGradient(colors: [Color(hex: 0xA77B4F), Color(hex: 0x6E4B2C)],
                                         startPoint: .top, endPoint: .bottom), lineWidth: 9)
            .overlay(
                RoundedRectangle(cornerRadius: max(radius - 9, 2), style: .continuous)
                    .strokeBorder(Color.black.opacity(0.25), lineWidth: 1)
                    .padding(9)
            )
            .accessibilityHidden(true)
    }
}

extension Stil {
    var istHolzpult: Bool { self == .pult && Stil.pultVariante == "b" }
    var istKreidetafel: Bool { self == .pult && Stil.pultVariante == "c" }

    /// Überschrift einer Kachel.
    var kachelTitelSchrift: Font {
        if istHolzpult { return .system(.subheadline, design: .serif).weight(.bold) }
        if istKreidetafel { return .custom("ChalkboardSE-Bold", size: 15) }
        return .subheadline.weight(.semibold)
    }

    /// Hintergrund der Leiste links als View (mit Maserung bzw. Tafel).
    @ViewBuilder var leistenFlaeche: some View {
        if istHolzpult {
            HolzMaserung()
        } else if istKreidetafel {
            KreideTafelFlaeche()
                .overlay(alignment: .trailing) {
                    // Holzleiste als Rahmen zur Arbeitsfläche.
                    LinearGradient(colors: [Color(hex: 0x8A6240), Color(hex: 0x5A3D27)], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 6)
                }
        } else {
            (leisteGrund ?? Palette.kachel)
        }
    }

    /// Markierter Ort in einer dunklen Leiste: helle Fläche, dunkle Schrift (gut lesbar).
    var leisteAktivFlaeche: Color? {
        if istHolzpult { return Color(hex: 0xE9C98F) }       // Messing
        if istKreidetafel { return Color(hex: 0xF4F1E6) }    // Kreideweiß
        if self == .candlelight { return Color(hex: 0xFBE3EA) }
        return nil
    }

    var leisteAktivSchrift: Color? {
        if istHolzpult { return Color(hex: 0x3B2A1E) }
        if istKreidetafel { return Color(hex: 0x23332B) }
        if self == .candlelight { return Color(hex: 0x8E5A74) }
        return nil
    }
}
