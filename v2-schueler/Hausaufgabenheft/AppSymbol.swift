import SwiftUI

/// Das App-Icon als kleines Symbol in der Oberfläche (abgerundet wie auf dem Home-Bildschirm).
struct AppSymbol: View {
    var groesse: CGFloat = 40

    var body: some View {
        Image("AppLogo")
            .resizable()
            .interpolation(.high)
            .frame(width: groesse, height: groesse)
            .clipShape(RoundedRectangle(cornerRadius: groesse * 0.225, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
            .accessibilityHidden(true)
    }
}
