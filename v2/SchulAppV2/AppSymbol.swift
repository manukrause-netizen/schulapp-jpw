import SwiftUI

/// Das App-Icon als kleines Symbol in der Oberfläche (abgerundet wie auf dem Home-Bildschirm).
struct AppSymbol: View {
    var groesse: CGFloat = 40

    var body: some View {
        // Ab etwa 80 pt das 1024er-Bild nehmen, sonst wird das Icon unscharf.
        Image(groesse > 80 ? "AppLogoGross" : "AppLogo")
            .resizable()
            .interpolation(.high)
            .frame(width: groesse, height: groesse)
            .clipShape(RoundedRectangle(cornerRadius: groesse * 0.225, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
            .accessibilityHidden(true)
    }
}

/// Kurzes Startbild: das App-Icon groß in der Mitte, blendet nach gut einer Sekunde aus.
struct StartBild: ViewModifier {
    @State private var sichtbar = true

    func body(content: Content) -> some View {
        ZStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if sichtbar {
                GeometryReader { geo in
                    ZStack {
                        Color(white: 0.97)
                        AppSymbol(groesse: min(300, max(180, min(geo.size.width, geo.size.height) * 0.38)))
                            .shadow(color: .black.opacity(0.18), radius: 20, y: 10)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
                .ignoresSafeArea()
                .transition(.opacity)
                .task {
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    withAnimation(.easeOut(duration: 0.5)) { sichtbar = false }
                }
            }
        }
    }
}

extension View {
    func mitStartBild() -> some View { modifier(StartBild()) }
}
