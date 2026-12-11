import SwiftUI

/// Aussehen der Tabs als quadratische App-Symbole – Farben wie im Schnellzugriff der Lehrer-App.
struct ServiceIcon {
    let name: String
    let symbol: String
    let color: Color

    static func forURL(_ url: URL?) -> ServiceIcon {
        let host = (url?.host ?? "").lowercased()
        let path = (url?.path ?? "").lowercased()
        func has(_ part: String) -> Bool { host == part || host.hasSuffix("." + part) }
        if path.hasSuffix("/pdf.html") { return ServiceIcon(name: "PDF", symbol: "doc.richtext", color: Color(hex: 0xd0453a)) }
        if has("schulmanager-online.de") { return ServiceIcon(name: "Schulmanager", symbol: "doc.text", color: Color(hex: 0x5a6b7b)) }
        if has("drive.bycs.de") { return ServiceIcon(name: "ByCS-Drive", symbol: "folder.fill", color: Color(hex: 0x66A590)) }
        if has("messenger.bycs.de") { return ServiceIcon(name: "ByCS-Messenger", symbol: "bubble.left.and.bubble.right.fill", color: Color(hex: 0x3b82c4)) }
        if has("mail.schule.bayern.de") || host.contains("outlook") { return ServiceIcon(name: "ByCS-Mail", symbol: "envelope.fill", color: Color(hex: 0xB25A5F)) }
        if has("lernplattform.bycs.de") { return ServiceIcon(name: "ByCS-Lernplattform", symbol: "book.fill", color: Color(hex: 0xc9a227)) }
        if has("mebis.bycs.de") { return ServiceIcon(name: "ByCS-Lernaufgaben", symbol: "book.fill", color: Color(hex: 0xc9a227)) }
        if has("portal.bycs.de") { return ServiceIcon(name: "ByCS-Dashboard", symbol: "house.fill", color: Color(hex: 0x2f6f8f)) }
        if has("ais-chat.schule") { return ServiceIcon(name: "AIS.chat", symbol: "sparkles", color: Color(hex: 0x7a6fb0)) }
        if has("bycs.de") { return ServiceIcon(name: "ByCS", symbol: "person.badge.key.fill", color: Color(hex: 0x2f6f8f)) }
        let short = host.replacingOccurrences(of: "www.", with: "").components(separatedBy: ".").first ?? ""
        return ServiceIcon(name: short.isEmpty ? "Seite" : short.capitalized, symbol: "globe", color: Color(hex: 0x8e8e93))
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255)
    }
}
