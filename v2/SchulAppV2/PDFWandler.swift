import Foundation
import WebKit
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Wandelt Dateien beim Austeilen in ein A4-PDF um – nur mit Bordmitteln von iPadOS/macOS.
///
/// iPad: Word, Excel, PowerPoint, Pages, Numbers, Keynote, RTF und HTML zeigt WebKit mit der
/// eingebauten Vorschau an; das wird als PDF „gedruckt“. Text und CSV werden selbst gesetzt.
/// Mac: Word, RTF, OpenDocument-Text und HTML über NSAttributedString, Excel/CSV als Tabelle,
/// Pages/Numbers/Keynote über die Vorschau-PDF in der Datei. PowerPoint geht am Mac nicht.
/// Bilder wandelt `Austeilen.bildAlsPDF` um.
@MainActor
enum PDFWandler {
    static let a4 = CGRect(x: 0, y: 0, width: 595.28, height: 841.89)
    static let a4quer = CGRect(x: 0, y: 0, width: 841.89, height: 595.28)
    static let rand: CGFloat = 42

    nonisolated static let textEndungen: Set<String> = ["txt", "text", "md", "csv", "tsv"]
    nonisolated static let iWorkEndungen: Set<String> = ["pages", "numbers", "key"]
    #if os(iOS)
    nonisolated static let webEndungen: Set<String> = ["doc", "docx", "docm", "dot", "dotx", "xls", "xlsx", "xlsm",
                                           "ppt", "pptx", "pps", "ppsx", "pages", "numbers", "key",
                                           "rtf", "html", "htm"]
    nonisolated static let endungen: Set<String> = textEndungen.union(webEndungen)
    #else
    nonisolated static let endungen: Set<String> = textEndungen.union(iWorkEndungen)
        .union(["doc", "docx", "docm", "dot", "dotx", "rtf", "odt", "html", "htm", "xlsx", "xlsm"])
    #endif

    /// Lässt sich die Endung (mit oder ohne Punkt) auf diesem Gerät umwandeln?
    nonisolated static func kann(_ ext: String) -> Bool {
        endungen.contains(ext.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")))
    }

    enum Fehler: LocalizedError {
        case format, leer, keineVorschau, zeit
        var errorDescription: String? {
            switch self {
            case .format: return "Format lässt sich auf diesem Gerät nicht umwandeln"
            case .leer: return "Umwandlung ergab kein PDF"
            case .keineVorschau: return "Datei enthält keine Vorschau zum Umwandeln"
            case .zeit: return "Umwandlung hat zu lange gedauert"
            }
        }
    }

    static func pdf(_ daten: Data, endung: String) async throws -> Data {
        let ext = endung.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard kann(ext) else { throw Fehler.format }
        let ergebnis: Data
        if ext == "csv" || ext == "tsv" {
            ergebnis = try await tabelle(zeilen(csv: text(daten), tab: ext == "tsv"))
        } else if textEndungen.contains(ext) {
            ergebnis = try reinText(text(daten))
        } else {
            ergebnis = try await plattform(daten, ext)
        }
        guard ergebnis.count > 200 else { throw Fehler.leer }
        return ergebnis
    }

    // MARK: Gemeinsame Helfer

    nonisolated static func text(_ d: Data) -> String {
        if d.starts(with: [0xEF, 0xBB, 0xBF]), let s = String(data: d.dropFirst(3), encoding: .utf8) { return s }
        return String(data: d, encoding: .utf8) ?? String(data: d, encoding: .windowsCP1252)
            ?? String(data: d, encoding: .isoLatin1) ?? ""
    }

    /// Einfacher CSV-Leser (Trenner ; , oder Tab, Anführungszeichen).
    nonisolated static func zeilen(csv: String, tab: Bool) -> [[String]] {
        let erste = csv.prefix { $0 != "\n" }
        let trenner: Character = tab ? "\t"
            : erste.filter { $0 == ";" }.count >= erste.filter { $0 == "," }.count ? ";" : ","
        var alle: [[String]] = [], zeile: [String] = [], feld = "", inZitat = false
        var it = Array(csv).makeIterator()
        while let c = it.next() {
            if inZitat {
                if c == "\"" { inZitat = false } else { feld.append(c) }
            } else if c == "\"" {
                inZitat = true
            } else if c == trenner {
                zeile.append(feld); feld = ""
            } else if c == "\n" || c == "\r\n" {
                zeile.append(feld); alle.append(zeile); zeile = []; feld = ""
            } else if c != "\r" {
                feld.append(c)
            }
        }
        if !feld.isEmpty || !zeile.isEmpty { zeile.append(feld); alle.append(zeile) }
        return alle
    }

    nonisolated static func html(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    nonisolated static func tabellenHTML(_ zeilen: [[String]]) -> String {
        let reihen = zeilen.map { z in "<tr>" + z.map { "<td>\(html($0))</td>" }.joined() + "</tr>" }.joined(separator: "\n")
        return """
        <html><head><meta charset="utf-8"><style>
        body { font-family: -apple-system, Helvetica, sans-serif; font-size: 10pt; color: #000; }
        table { border-collapse: collapse; width: 100%; }
        td { border: 0.5pt solid #888; padding: 2pt 4pt; vertical-align: top; }
        tr:first-child td { font-weight: bold; background: #eee; }
        </style></head><body><table>\(reihen)</table></body></html>
        """
    }

    static func tabelle(_ zeilen: [[String]]) async throws -> Data {
        let spalten = zeilen.map(\.count).max() ?? 0
        return try await htmlDrucken(tabellenHTML(zeilen), quer: spalten > 6)
    }

    // MARK: - iPad

    #if os(iOS)
    private static func plattform(_ daten: Data, _ ext: String) async throws -> Data {
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("pdfwandler-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: ordner) }
        let datei = ordner.appendingPathComponent("datei." + ext)
        try daten.write(to: datei)
        return try await webDrucken(quer: false) { $0.loadFileURL(datei, allowingReadAccessTo: ordner) }
    }

    static func htmlDrucken(_ html: String, quer: Bool) async throws -> Data {
        try await webDrucken(quer: quer) { $0.loadHTMLString(html, baseURL: nil) }
    }

    private static func reinText(_ s: String) throws -> Data {
        let f = UISimpleTextPrintFormatter(text: s)
        f.font = UIFont.systemFont(ofSize: 11)
        f.color = .black
        return try drucken(f, seite: a4)
    }

    private static func webDrucken(quer: Bool, laden: (WKWebView) -> Void) async throws -> Data {
        let seite = quer ? a4quer : a4
        let web = WKWebView(frame: CGRect(x: -20000, y: 0, width: seite.width, height: seite.height))
        web.isOpaque = false
        web.backgroundColor = .white
        // Unsichtbar ins Fenster hängen – die Vorschau von Office-/iWork-Dateien rendert sonst nicht zuverlässig.
        let fenster = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first
        fenster?.addSubview(web)
        defer { web.removeFromSuperview() }
        let warten = Laden()
        web.navigationDelegate = warten
        laden(web)
        try await warten.fertig(sekunden: 20)
        try await Task.sleep(nanoseconds: 800_000_000)   // Vorschau fertig zeichnen lassen
        return try drucken(web.viewPrintFormatter(), seite: seite)
    }

    private static func drucken(_ f: UIPrintFormatter, seite: CGRect) throws -> Data {
        let r = UIPrintPageRenderer()
        r.addPrintFormatter(f, startingAtPageAt: 0)
        r.setValue(seite, forKey: "paperRect")
        r.setValue(seite.insetBy(dx: rand, dy: rand), forKey: "printableRect")
        let aus = NSMutableData()
        UIGraphicsBeginPDFContextToData(aus, seite, nil)
        r.prepare(forDrawingPages: NSRange(location: 0, length: r.numberOfPages))
        for i in 0..<r.numberOfPages {
            UIGraphicsBeginPDFPage()
            r.drawPage(at: i, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()
        guard r.numberOfPages > 0 else { throw Fehler.leer }
        return aus as Data
    }

    /// Wartet, bis WebKit die Datei geladen hat.
    private final class Laden: NSObject, WKNavigationDelegate {
        private var fortsetzung: CheckedContinuation<Void, Error>?
        private var ergebnis: Result<Void, Error>?

        func fertig(sekunden: Double) async throws {
            if let ergebnis { return try ergebnis.get() }
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
                fortsetzung = c
                DispatchQueue.main.asyncAfter(deadline: .now() + sekunden) { [weak self] in self?.ende(.failure(Fehler.zeit)) }
            }
        }

        private func ende(_ r: Result<Void, Error>) {
            guard ergebnis == nil else { return }
            ergebnis = r
            fortsetzung?.resume(with: r)
            fortsetzung = nil
        }

        func webView(_ w: WKWebView, didFinish n: WKNavigation!) { ende(.success(())) }
        func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { ende(.failure(e)) }
        func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { ende(.failure(e)) }
    }

    // MARK: - Mac

    #else
    private static func plattform(_ daten: Data, _ ext: String) async throws -> Data {
        switch ext {
        case "pages", "numbers", "key":
            return try iWorkVorschau(daten)
        case "xlsx", "xlsm":
            return try await tabelle(XLSX.zeilen(daten))
        case "docx", "dotx", "docm":
            // Eigener Leser, weil der Word-Import von macOS die Bilder weglässt.
            if let text = try? DocxLeser.text(daten, breite: a4.width - 2 * rand), text.length > 0 {
                return try drucken(text, seite: a4)
            }
            fallthrough
        default:
            let typ: NSAttributedString.DocumentType
            switch ext {
            case "doc", "dot": typ = .docFormat
            case "docx", "dotx", "docm": typ = .officeOpenXML
            case "odt": typ = .openDocument
            case "html", "htm": typ = .html
            default: typ = .rtf
            }
            var opts: [NSAttributedString.DocumentReadingOptionKey: Any] = [.documentType: typ]
            if typ == .html { opts[.characterEncoding] = String.Encoding.utf8.rawValue }
            let text = try NSAttributedString(data: daten, options: opts, documentAttributes: nil)
            return try drucken(text, seite: a4)
        }
    }

    static func htmlDrucken(_ html: String, quer: Bool) async throws -> Data {
        let text = try NSAttributedString(data: Data(html.utf8),
                                          options: [.documentType: NSAttributedString.DocumentType.html,
                                                    .characterEncoding: String.Encoding.utf8.rawValue],
                                          documentAttributes: nil)
        return try drucken(text, seite: quer ? a4quer : a4)
    }

    private static func reinText(_ s: String) throws -> Data {
        try drucken(NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: 11),
                                                               .foregroundColor: NSColor.black]), seite: a4)
    }

    /// Pages, Numbers und Keynote speichern meist eine fertige Vorschau-PDF in der Datei (ZIP).
    private static func iWorkVorschau(_ daten: Data) throws -> Data {
        let eintraege = try XLSX.zipEintraege(daten) { $0.lowercased().hasSuffix("preview.pdf") }
        let pdf = eintraege.first { $0.key.lowercased().hasSuffix("preview.pdf") }?.value
        guard let pdf, pdf.starts(with: Array("%PDF".utf8)) else { throw Fehler.keineVorschau }
        return pdf
    }

    /// Setzt Text auf A4-Seiten und speichert über einen unsichtbaren Druckauftrag als PDF.
    private static func drucken(_ text: NSAttributedString, seite: CGRect) throws -> Data {
        let ziel = FileManager.default.temporaryDirectory.appendingPathComponent("pdfwandler-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: ziel) }
        let info = NSPrintInfo()
        info.paperSize = seite.size
        info.orientation = seite.width > seite.height ? .landscape : .portrait
        info.topMargin = rand; info.bottomMargin = rand; info.leftMargin = rand; info.rightMargin = rand
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.isHorizontallyCentered = false
        info.isVerticallyCentered = false
        info.jobDisposition = .save
        info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = ziel

        let breite = seite.width - 2 * rand
        // TextKit 1 ausdrücklich: nur damit werden Tabellen (NSTextTable) und Bilder sicher gedruckt.
        let speicher = NSTextStorage()
        let layout = NSLayoutManager()
        speicher.addLayoutManager(layout)
        let behaelter = NSTextContainer(size: NSSize(width: breite, height: .greatestFiniteMagnitude))
        layout.addTextContainer(behaelter)
        let ansicht = NSTextView(frame: NSRect(x: 0, y: 0, width: breite, height: 10), textContainer: behaelter)
        ansicht.appearance = NSAppearance(named: .aqua)
        ansicht.drawsBackground = true
        ansicht.backgroundColor = .white
        ansicht.textContainerInset = .zero
        ansicht.textContainer?.lineFragmentPadding = 0
        ansicht.textContainer?.widthTracksTextView = true
        ansicht.isVerticallyResizable = true
        ansicht.textStorage?.setAttributedString(text)
        if let lm = ansicht.layoutManager, let tc = ansicht.textContainer {
            lm.ensureLayout(for: tc)
            ansicht.setFrameSize(NSSize(width: breite, height: max(lm.usedRect(for: tc).height, 10)))
        }
        let auftrag = NSPrintOperation(view: ansicht, printInfo: info)
        auftrag.showsPrintPanel = false
        auftrag.showsProgressPanel = false
        guard auftrag.run(), let pdf = try? Data(contentsOf: ziel) else { throw Fehler.leer }
        return pdf
    }
    #endif
}

extension XLSX {
    /// Erstes Tabellenblatt als Zeilen (für die PDF-Umwandlung).
    static func zeilen(_ data: Data) throws -> [[String]] {
        let dateien = try zipEintraege(data)
        let geteilt = dateien["xl/sharedStrings.xml"].map(SharedStringsParser.lesen) ?? []
        let blattName = dateien.keys.filter { $0.hasPrefix("xl/worksheets/sheet") && $0.hasSuffix(".xml") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }.first
        guard let name = blattName, let blatt = dateien[name] else { throw DateiLeser.Fehler.unlesbar }
        return BlattParser.lesen(blatt, geteilt: geteilt)
    }
}
