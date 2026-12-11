import Foundation

/// Das Austeiltool (bisher das Lesezeichen „Austeilen“ in Safari) ist im ByCS-Drive-Tab eingebaut.
enum AustTool {
    /// Code des Lesezeichens. Er wird aus der eingebauten index.html gelesen,
    /// damit er immer zur Version der Lehrer-App passt (keine zweite Kopie).
    static let script: String? = {
        guard let url = Bundle.main.url(forResource: "index", withExtension: "html"),
              let html = try? String(contentsOf: url, encoding: .utf8),
              let start = html.range(of: "BM='javascript:"),
              let end = html[start.upperBound...].firstIndex(of: "'") else { return nil }
        return String(html[start.upperBound..<end]).removingPercentEncoding
    }()

    static func isDrive(_ url: URL?) -> Bool {
        let host = (url?.host ?? "").lowercased()
        return host == "drive.bycs.de" || host.hasSuffix(".drive.bycs.de")
    }
}
