import Foundation
import Compression
import PDFKit
import UniformTypeIdentifiers

/// Liest Schülerlisten aus Excel (.xlsx), PDF und Textdateien als Text mit Tabulatoren,
/// den SchuelerImport dann auswertet. Alles läuft auf dem Gerät, ohne Zusatzprogramme.
enum DateiLeser {
    static let xlsx = UTType("org.openxmlformats.spreadsheetml.sheet") ?? .spreadsheet
    static let typen: [UTType] = [xlsx, .spreadsheet, .pdf, .commaSeparatedText, .tabSeparatedText, .plainText, .text]

    enum Fehler: LocalizedError {
        case altesExcel, unlesbar
        var errorDescription: String? {
            switch self {
            case .altesExcel: return "Ältere Excel-Dateien (.xls) bitte in Excel als .xlsx oder CSV speichern."
            case .unlesbar: return "Die Datei konnte nicht gelesen werden."
            }
        }
    }

    static func text(aus url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        switch url.pathExtension.lowercased() {
        case "xlsx", "xlsm": return try XLSX.text(data)
        case "xls": throw Fehler.altesExcel
        case "pdf": return try pdfText(data)
        default:
            return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252) ?? ""
        }
    }

    /// PDF-Text; Spalten (mehrere Leerzeichen) werden zu Tabulatoren.
    static func pdfText(_ data: Data) throws -> String {
        guard let doc = PDFDocument(data: data) else { throw Fehler.unlesbar }
        var zeilen: [String] = []
        for i in 0..<doc.pageCount {
            guard let t = doc.page(at: i)?.string else { continue }
            for z in t.components(separatedBy: .newlines) {
                let tab = z.replacingOccurrences(of: #"[ \u{00A0}]{2,}"#, with: "\t", options: .regularExpression)
                zeilen.append(tab)
            }
        }
        return zeilen.joined(separator: "\n")
    }
}

/// Minimaler Leser für .xlsx (ZIP mit XML): erstes Tabellenblatt als Text mit Tabulatoren.
enum XLSX {
    static func text(_ data: Data) throws -> String {
        let dateien = try zipEintraege(data)
        let geteilt = dateien["xl/sharedStrings.xml"].map(SharedStringsParser.lesen) ?? []
        let blattName = dateien.keys.filter { $0.hasPrefix("xl/worksheets/sheet") && $0.hasSuffix(".xml") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }.first
        guard let name = blattName, let blatt = dateien[name] else { throw DateiLeser.Fehler.unlesbar }
        let zeilen = BlattParser.lesen(blatt, geteilt: geteilt)
        return zeilen.map { $0.joined(separator: "\t") }.joined(separator: "\n")
    }

    // MARK: ZIP

    private static func u16(_ d: [UInt8], _ o: Int) -> Int { Int(d[o]) | Int(d[o + 1]) << 8 }
    private static func u32(_ d: [UInt8], _ o: Int) -> Int { u16(d, o) | u16(d, o + 2) << 16 }

    /// Nur die XML-Dateien, die gebraucht werden, entpacken.
    /// Standard: nur die Teile einer Excel-Datei. `nur` wählt andere Einträge (z. B. Word).
    static func zipEintraege(_ data: Data, nur: ((String) -> Bool)? = nil) throws -> [String: Data] {
        let d = [UInt8](data)
        guard d.count > 22 else { throw DateiLeser.Fehler.unlesbar }
        var eocd = -1
        var i = d.count - 22
        while i >= max(0, d.count - 66_000) {
            if u32(d, i) == 0x06054b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw DateiLeser.Fehler.unlesbar }
        let anzahl = u16(d, eocd + 10)
        var p = u32(d, eocd + 16)
        var out: [String: Data] = [:]
        for _ in 0..<anzahl {
            guard p + 46 <= d.count, u32(d, p) == 0x02014b50 else { break }
            let methode = u16(d, p + 10)
            let gepackt = u32(d, p + 20), groesse = u32(d, p + 24)
            let nLen = u16(d, p + 28), eLen = u16(d, p + 30), kLen = u16(d, p + 32)
            let lokal = u32(d, p + 42)
            let name = String(decoding: d[(p + 46)..<(p + 46 + nLen)], as: UTF8.self)
            p += 46 + nLen + eLen + kLen
            guard nur?(name) ?? (name == "xl/sharedStrings.xml" || (name.hasPrefix("xl/worksheets/sheet") && name.hasSuffix(".xml"))) else { continue }
            guard lokal + 30 <= d.count, u32(d, lokal) == 0x04034b50 else { continue }
            let start = lokal + 30 + u16(d, lokal + 26) + u16(d, lokal + 28)
            guard start + gepackt <= d.count else { continue }
            let roh = Array(d[start..<(start + gepackt)])
            if methode == 0 { out[name] = Data(roh) }
            else if methode == 8, let x = inflate(roh, groesse: groesse) { out[name] = x }
        }
        return out
    }

    private static func inflate(_ roh: [UInt8], groesse: Int) -> Data? {
        guard groesse > 0 else { return Data() }
        var ziel = [UInt8](repeating: 0, count: groesse)
        let n = roh.withUnsafeBufferPointer { src in
            ziel.withUnsafeMutableBufferPointer { dst in
                compression_decode_buffer(dst.baseAddress!, groesse, src.baseAddress!, roh.count, nil, COMPRESSION_ZLIB)
            }
        }
        return n > 0 ? Data(ziel[0..<n]) : nil
    }
}

/// xl/sharedStrings.xml → Liste der Texte
final class SharedStringsParser: NSObject, XMLParserDelegate {
    private var liste: [String] = []
    private var akt = ""
    private var imT = false

    static func lesen(_ data: Data) -> [String] {
        let p = SharedStringsParser()
        let x = XMLParser(data: data)
        x.delegate = p
        x.parse()
        return p.liste
    }

    func parser(_ parser: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        if e == "si" { akt = "" }
        if e == "t" { imT = true }
    }
    func parser(_ parser: XMLParser, foundCharacters s: String) { if imT { akt += s } }
    func parser(_ parser: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
        if e == "t" { imT = false }
        if e == "si" { liste.append(akt) }
    }
}

/// Tabellenblatt → Zeilen mit Zellen (Lücken werden mit leeren Zellen aufgefüllt).
final class BlattParser: NSObject, XMLParserDelegate {
    private let geteilt: [String]
    private var zeilen: [[String]] = []
    private var zeile: [Int: String] = [:]
    private var spalte = 0
    private var typ = ""
    private var wert = ""
    private var imWert = false

    init(geteilt: [String]) { self.geteilt = geteilt }

    static func lesen(_ data: Data, geteilt: [String]) -> [[String]] {
        let p = BlattParser(geteilt: geteilt)
        let x = XMLParser(data: data)
        x.delegate = p
        x.parse()
        return p.zeilen
    }

    /// „C12“ → 2
    static func spaltenIndex(_ ref: String) -> Int {
        var n = 0
        for ch in ref.uppercased() {
            guard let a = ch.asciiValue, a >= 65, a <= 90 else { break }
            n = n * 26 + Int(a - 64)
        }
        return max(n - 1, 0)
    }

    func parser(_ parser: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String] = [:]) {
        switch e {
        case "row": zeile = [:]
        case "c":
            spalte = a["r"].map(Self.spaltenIndex) ?? (zeile.keys.max().map { $0 + 1 } ?? 0)
            typ = a["t"] ?? ""
            wert = ""
        case "v", "t": imWert = true
        default: break
        }
    }
    func parser(_ parser: XMLParser, foundCharacters s: String) { if imWert { wert += s } }
    func parser(_ parser: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
        switch e {
        case "v", "t": imWert = false
        case "c":
            var w = wert
            if typ == "s", let i = Int(w), geteilt.indices.contains(i) { w = geteilt[i] }
            if w.hasSuffix(".0"), Double(w) != nil { w.removeLast(2) }
            zeile[spalte] = w.replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: " ")
        case "row":
            if let maxS = zeile.keys.max() {
                zeilen.append((0...maxS).map { zeile[$0] ?? "" })
            }
        default: break
        }
    }
}
