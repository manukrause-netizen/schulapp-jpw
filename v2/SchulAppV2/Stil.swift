import SwiftUI
import CoreText
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Gestaltung von Teach4All (Lehrer-App) nach dem Design-Canvas „One4All und One4Me App-Icons“:
/// Überschriften in Climate Crisis, Kennzeichnungen in Space Mono, Hervorhebungen als schief geklebter Sticker.
/// Gegenstück: v2-schueler/Hausaufgabenheft/Stil.swift (Learn4All) – gleiche Bausteine, eigene Farben. Bei Änderungen beide anpassen.
enum Stil {
    /// Dunkle Farbe (Petrol), z. B. für Flächen.
    static let dunkel = Color(red: 38 / 255, green: 52 / 255, blue: 58 / 255)
    /// Farbe der Sticker.
    static let akzent = Color(red: 184 / 255, green: 145 / 255, blue: 63 / 255)
    /// Schrift auf dem Sticker.
    static let akzentText = Color(red: 38 / 255, green: 52 / 255, blue: 58 / 255)

    static let anzeigeName = "ClimateCrisis-Regular"
    static let monoName = "SpaceMono-Regular"
    static let monoFettName = "SpaceMono-Bold"

    /// Schriften aus dem App-Paket anmelden (ohne Info.plist-Eintrag, auf iPad und Mac gleich). Einmal beim Start.
    static func schriftenLaden() {
        for name in ["ClimateCrisis-Regular", "SpaceMono-Regular", "SpaceMono-Bold"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        #if os(iOS)
        // Seitentitel überall im Stil der Überschriften.
        let a = UINavigationBarAppearance()
        a.configureWithDefaultBackground()
        if let gross = UIFont(name: anzeigeName, size: 30) {
            a.largeTitleTextAttributes = [.font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: gross)]
        }
        if let klein = UIFont(name: monoFettName, size: 17) {
            a.titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: klein)]
        }
        UINavigationBar.appearance().standardAppearance = a
        UINavigationBar.appearance().compactAppearance = a
        UINavigationBar.appearance().scrollEdgeAppearance = a
        #endif
    }
}

extension Font {
    /// Große Überschrift (Climate Crisis), wächst mit der Schriftgröße mit.
    static func anzeige(_ groesse: CGFloat, relativeTo stil: Font.TextStyle = .largeTitle) -> Font {
        .custom(Stil.anzeigeName, size: groesse, relativeTo: stil)
    }
    /// Kennzeichnung, Datum, Abschnittsköpfe (Space Mono).
    static func mono(_ groesse: CGFloat, fett: Bool = false, relativeTo stil: Font.TextStyle = .body) -> Font {
        .custom(fett ? Stil.monoFettName : Stil.monoName, size: groesse, relativeTo: stil)
    }
}

/// Hervorgehobener Text wie ein schief aufgeklebter Sticker: Space Mono fett, gesperrt, farbig hinterlegt.
struct Sticker: View {
    var text: String
    var groesse: CGFloat = 14
    var farbe: Color = Stil.akzent
    var textFarbe: Color = Stil.akzentText
    var winkel: Double = -5

    init(_ text: String, groesse: CGFloat = 14, farbe: Color = Stil.akzent, textFarbe: Color = Stil.akzentText, winkel: Double = -5) {
        self.text = text; self.groesse = groesse; self.farbe = farbe; self.textFarbe = textFarbe; self.winkel = winkel
    }

    var body: some View {
        Text(text.uppercased(with: Locale(identifier: "de_DE")))
            .font(.mono(groesse, fett: true, relativeTo: .subheadline))
            .tracking(groesse * 0.14)
            .lineLimit(1)
            .foregroundStyle(textFarbe)
            .padding(.leading, groesse * 0.7).padding(.trailing, groesse * 0.55)
            .padding(.vertical, groesse * 0.32)
            .background(Rectangle().fill(farbe))
            .rotationEffect(.degrees(winkel))
            .padding(.vertical, groesse * 0.25)
            .accessibilityLabel(text)
    }
}

/// Seitenkopf wie im Entwurf: Datum (oder Zeile darüber) in Space Mono, Titel in Climate Crisis, daneben ein Sticker.
struct SeitenKopf: View {
    var titel: String
    var zeile: String? = nil
    var sticker: String? = nil
    var groesse: CGFloat = 40

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let zeile {
                Text(zeile.uppercased(with: Locale(identifier: "de_DE")))
                    .font(.mono(15, relativeTo: .subheadline)).foregroundStyle(.secondary)
            }
            HStack(alignment: .center, spacing: 14) {
                Text(titel).font(.anzeige(groesse)).foregroundStyle(.primary)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                if let sticker, !sticker.isEmpty { Sticker(sticker, groesse: 15) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Kopf einer Karte: Space Mono fett, gesperrt, in Großbuchstaben (wie „STUNDENPLAN“ im Entwurf).
struct KartenTitel: View {
    var titel: String
    var symbol: String?

    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).font(.subheadline.weight(.semibold)) }
            Text(titel.uppercased(with: Locale(identifier: "de_DE")))
                .font(.mono(13, fett: true, relativeTo: .subheadline)).tracking(1.3)
        }
        .foregroundStyle(.secondary)
    }
}

extension View {
    /// Blendet den Standard-Seitentitel aus, wenn die Seite einen eigenen SeitenKopf zeigt.
    @ViewBuilder func ohneSeitentitel() -> some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            self.toolbar(removing: .title)
        } else {
            #if os(iOS)
            self.navigationBarTitleDisplayMode(.inline)
            #else
            self
            #endif
        }
    }
}
