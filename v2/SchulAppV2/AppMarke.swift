import SwiftUI

/// Kleines App-Icon unten rechts in jeder Ansicht (rein zur Zierde, Tipps gehen durch).
struct AppMarke: View {
    var groesse: CGFloat = 26

    var body: some View {
        Image("AppLogo")
            .resizable()
            .interpolation(.high)
            .frame(width: groesse, height: groesse)
            .clipShape(RoundedRectangle(cornerRadius: groesse * 0.225, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
            .opacity(0.9)
            .padding(10)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Legt das kleine App-Icon unten rechts über die Ansicht.
    func mitAppMarke() -> some View {
        overlay(alignment: .bottomTrailing) { AppMarke() }
    }
}
