import SwiftUI

/// Copyright-Hinweis für Exporte und Einstellungen.
enum Copyright {
    static let text = "© Lehrerpult · M. Krause"
}

extension View {
    /// Kleiner Copyright-Hinweis unten rechts auf einer Exportseite (PDF/Bild).
    func mitCopyright(groesse: CGFloat = 6.5) -> some View {
        overlay(alignment: .bottomTrailing) {
            Text(Copyright.text)
                .font(.system(size: groesse))
                .foregroundStyle(Color.gray)
                .padding(.trailing, groesse * 2)
                .padding(.bottom, groesse * 1.2)
        }
    }
}
