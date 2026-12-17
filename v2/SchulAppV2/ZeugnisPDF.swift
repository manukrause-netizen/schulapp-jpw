import SwiftUI
import CoreText
#if os(iOS)
import UIKit
private typealias PFont = UIFont
private typealias PColor = UIColor
#else
import AppKit
private typealias PFont = NSFont
private typealias PColor = NSColor
#endif

/// Kopiert Text in die Zwischenablage.
enum Zwischenablage {
    static func kopiere(_ s: String) {
        #if os(iOS)
        UIPasteboard.general.string = s
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
        #endif
    }
}

// MARK: - Inhalt eines Zeugnisses

/// Alles, was im Zeugnis steht – für PDF, Vorschau und Kopieren.
struct ZeugnisInhalt {
    struct Fach { let name: String; let note: String; let text: String; var wahlpflicht = false; var fach = "" }
    var art: ZeugnisArt
    var schule: String
    var titel: String
    var untertitel: String?
    var schuljahr: String
    var name: String
    var geboren: String?
    var klasse: String
    var jahrgang: Int?
    var sozial: String
    var lav: String
    var faecher: [Fach]
    var engagement: String
    var bemerkungen: String
    var gefaehrdung: String?
    var ortDatum: String
    var schulleitung: String
    var klassenleitung: String
    var strich: Bool
    // Lernentwicklungsgespräch
    var stufen: [String: String] = [:]
    var ziele: [LEGZiel] = []
    /// LEG: Teilnehmende (nil = Standardzeile).
    var teilnehmende: String? = nil

    /// JPW: nach jedem Absatz „-/-“.
    func absatz(_ t: String) -> String { Self.absatz(t, strich: strich) }

    static func absatz(_ t: String, strich: Bool) -> String {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        guard strich, !s.isEmpty else { return s }
        return s.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.map { $0.hasSuffix("-/-") ? $0 : $0 + " -/-" }.joined(separator: "\n")
    }

    /// Ganzer Text (z. B. zum Kopieren).
    var gesamttext: String {
        var t: [String] = ["\(titel) \(schuljahr) – \(name), Klasse \(klasse)"]
        if !sozial.isEmpty { t += ["Sozialverhalten", absatz(sozial)] }
        if !lav.isEmpty { t += ["Lern- und Arbeitsverhalten", absatz(lav)] }
        for f in faecher { t.append("\(f.name): \(Zeugnis.notenWort(f.note))" + (f.text.isEmpty ? "" : "\n" + absatz(f.text))) }
        if !engagement.isEmpty { t += ["Zusätzliches Engagement", absatz(engagement)] }
        if !bemerkungen.isEmpty { t += ["Bemerkungen", absatz(bemerkungen)] }
        if let g = gefaehrdung { t += ["Gefährdung", absatz(g)] }
        return t.joined(separator: "\n\n")
    }
}

extension SyncStore {
    func zeugnisInhalt(_ e: ZeugnisEintrag, klasse k: Klasse, schueler s: Schueler) -> ZeugnisInhalt {
        let v = zeugnisVorgaben
        let sprache = ZeugnisSprache(s)
        let jg = k.jahrgang
        let titel: String
        switch e.art {
        case .zwischen: titel = "Zwischenzeugnis"
        case .jahres: titel = "Jahreszeugnis"
        case .abschluss: titel = "Zeugnis über den erfolgreichen Abschluss der Mittelschule"
        case .leg: titel = "Protokoll des Lernentwicklungsgesprächs"
        }
        let texte = zeugnisTexte(e, sprache: sprache, jahrgang: jg)
        let faecher = zeugnisFaecher(e).compactMap { f -> ZeugnisInhalt.Fach? in
            let note = zeugnisNote(e, fach: f, klasse: k, schueler: s) ?? ""
            return ZeugnisInhalt.Fach(name: Zeugnis.fachName(f), note: note,
                                      text: texte[Bausteine.fachID(f)] ?? "",
                                      wahlpflicht: Zeugnis.istWahlpflicht(f, jahrgang: jg), fach: f)
        }
        var bem = e.bemerkungen
        if let p = e.projektNote, (jg ?? 0) >= 9, !k.istMZug, e.art != .zwischen {
            bem = "Gesamtnote der Projektprüfung: \(p) (\(Zeugnis.notenWort(String(p))))" + (bem.isEmpty ? "" : "\n" + bem)
        }
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year()
        return ZeugnisInhalt(
            art: e.art, schule: v.schule, titel: titel,
            untertitel: k.istMZug ? "Mittlere-Reife-Zug" : nil,
            schuljahr: e.schuljahr, name: "\(s.vorname) \(s.nachname)",
            geboren: s.geburtsdatum.map { $0.formatted(df) }, klasse: k.name, jahrgang: jg,
            sozial: texte["sozial"] ?? "",
            lav: texte["lav"] ?? "",
            faecher: faecher,
            engagement: e.engagement, bemerkungen: bem,
            gefaehrdung: (e.art == .zwischen || e.art == .leg) ? e.gefaehrdung?.satz(jahrgang: jg) : nil,
            ortDatum: (v.ort.isEmpty ? "" : v.ort + ", ") + ((e.art == .leg ? e.gespraech : nil) ?? zeugnisDatum(e.art)).formatted(df),
            schulleitung: v.schulleitung, klassenleitung: v.klassenleitung, strich: v.strichStrich,
            stufen: e.stufen, ziele: e.ziele ?? [], teilnehmende: e.teilnehmende)
    }
}

// MARK: - PDF-Satz mit Blocksatz und Silbentrennung

/// Schreibt Textblöcke auf A4-Seiten. Ein Textfeld wird nie über einen Seitenumbruch geteilt
/// (Zeugnismuster Nr. 1.1), außer es ist länger als eine ganze Seite.
@MainActor
final class PDFSatz {
    let breite: CGFloat = 595, hoehe: CGFloat = 842
    let links: CGFloat = 62, rechts: CGFloat = 50, oben: CGFloat = 50, unten: CGFloat = 56
    var innen: CGFloat { breite - links - rechts }
    private(set) var y: CGFloat = 0
    private let ctx: CGContext
    private var offen = false
    private var seitenNr = 0
    var fusszeile: String?
    /// Kopfzeile ab der 2. Seite eines Dokuments (z. B. „2. Seite des Zwischenzeugnisses … für Name“).
    var folgeKopf: ((Int) -> NSAttributedString)?
    private var seiteImDokument = 0

    /// Beginnt ein neues Dokument (Seitenzählung für die Folgeseiten-Kopfzeile).
    func neuesDokument() {
        seiteImDokument = 0
        neueSeite()
    }

    init?(url: URL) {
        var box = CGRect(x: 0, y: 0, width: 595, height: 842)
        guard let c = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        ctx = c
    }

    static let schrift = "ArialMT"

    static func font(_ groesse: CGFloat, fett: Bool = false) -> Any {
        let name = fett ? "Arial-BoldMT" : schrift
        #if os(iOS)
        return UIFont(name: name, size: groesse) ?? (fett ? UIFont.boldSystemFont(ofSize: groesse) : UIFont.systemFont(ofSize: groesse))
        #else
        return NSFont(name: name, size: groesse) ?? (fett ? NSFont.boldSystemFont(ofSize: groesse) : NSFont.systemFont(ofSize: groesse))
        #endif
    }

    enum Ausrichtung { case links, block, mitte, rechts }

    static func text(_ s: String, groesse: CGFloat = 11, fett: Bool = false, ausrichtung: Ausrichtung = .block,
                     grau: Bool = false, abstand: CGFloat = 2) -> NSAttributedString {
        let p = NSMutableParagraphStyle()
        switch ausrichtung {
        case .links: p.alignment = .left
        case .block: p.alignment = .justified
        case .mitte: p.alignment = .center
        case .rechts: p.alignment = .right
        }
        p.hyphenationFactor = ausrichtung == .block ? 1 : 0
        p.lineSpacing = abstand
        p.paragraphSpacing = 3
        var a: [NSAttributedString.Key: Any] = [
            .font: font(groesse, fett: fett),
            .paragraphStyle: p,
            .foregroundColor: grau ? PColor.darkGray : PColor.black,
            NSAttributedString.Key(kCTLanguageAttributeName as String): "de"
        ]
        a[.kern] = 0
        return NSAttributedString(string: s, attributes: a)
    }

    private struct Satz {
        let storage: NSTextStorage
        let lm: NSLayoutManager
        let tc: NSTextContainer
        let hoehe: CGFloat
    }

    private func setze(_ a: NSAttributedString, breite w: CGFloat) -> Satz {
        let storage = NSTextStorage(attributedString: a)
        let lm = NSLayoutManager()
        storage.addLayoutManager(lm)
        let tc = NSTextContainer(size: CGSize(width: w, height: 100_000))
        tc.lineFragmentPadding = 0
        lm.addTextContainer(tc)
        lm.ensureLayout(for: tc)
        return Satz(storage: storage, lm: lm, tc: tc, hoehe: ceil(lm.usedRect(for: tc).height))
    }

    func hoehe(_ a: NSAttributedString, breite w: CGFloat) -> CGFloat { setze(a, breite: w).hoehe }

    // MARK: Seiten

    func neueSeite() {
        if offen { seiteBeenden() }
        ctx.beginPDFPage(nil)
        ctx.saveGState()
        ctx.translateBy(x: 0, y: hoehe)
        ctx.scaleBy(x: 1, y: -1)
        #if os(iOS)
        UIGraphicsPushContext(ctx)
        #else
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        #endif
        offen = true
        seitenNr += 1
        seiteImDokument += 1
        y = oben
        if seiteImDokument > 1, let k = folgeKopf?(seiteImDokument) {
            y += zeichne(k, x: links, y: y, breite: innen) + 18
        }
    }

    private func seiteBeenden() {
        if let f = fusszeile {
            zeichne(Self.text("\(f) – Seite \(seitenNr)", groesse: 8, ausrichtung: .rechts, grau: true),
                    x: links, y: hoehe - unten + 20, breite: innen)
        }
        #if os(iOS)
        UIGraphicsPopContext()
        #else
        NSGraphicsContext.restoreGraphicsState()
        #endif
        ctx.restoreGState()
        ctx.endPDFPage()
        offen = false
    }

    /// Füllt das aktuelle Dokument mit leeren Seiten auf ein Vielfaches von 4 auf
    /// (LEG-Bogen = ein DIN-A3-Blatt, mittig gefaltet: 4 A4-Seiten).
    func vierSeitig() {
        guard offen else { return }
        let f = fusszeile
        fusszeile = nil
        while seiteImDokument % 4 != 0 { neueSeite() }
        fusszeile = f
    }

    func schliessen() {
        if offen { seiteBeenden() }
        ctx.closePDF()
    }

    /// Neue Seite, wenn weniger als `platz` übrig ist.
    func brauche(_ platz: CGFloat) {
        if !offen || y + platz > hoehe - unten { neueSeite() }
    }

    func abstand(_ d: CGFloat) { y += d }

    @discardableResult
    private func zeichne(_ a: NSAttributedString, x: CGFloat, y: CGFloat, breite w: CGFloat) -> CGFloat {
        let s = setze(a, breite: w)
        s.lm.drawGlyphs(forGlyphRange: s.lm.glyphRange(for: s.tc), at: CGPoint(x: x, y: y))
        return s.hoehe
    }

    /// Textblock in voller Breite (oder eingerückt); wird nicht über Seiten geteilt.
    func block(_ a: NSAttributedString, einzug: CGFloat = 0, mitDavor davor: NSAttributedString? = nil) {
        let w = innen - einzug
        var h = hoehe(a, breite: w)
        if let davor { h += hoehe(davor, breite: innen) + 4 }
        brauche(min(h, hoehe - oben - unten))
        if let davor { y += zeichne(davor, x: links, y: y, breite: innen) + 4 }
        y += zeichne(a, x: links + einzug, y: y, breite: w)
    }

    /// Zwei Spalten in einer Zeile (z. B. Fach links, Note rechts).
    func zeile(_ l: NSAttributedString, _ r: NSAttributedString, rechtsBreite: CGFloat = 160) {
        let wl = innen - rechtsBreite - 10
        let h = max(hoehe(l, breite: wl), hoehe(r, breite: rechtsBreite))
        brauche(h)
        zeichne(l, x: links, y: y, breite: wl)
        zeichne(r, x: links + innen - rechtsBreite, y: y, breite: rechtsBreite)
        y += h
    }

    func linie(dick: CGFloat = 0.5, von: CGFloat? = nil, bis: CGFloat? = nil) {
        ctx.setStrokeColor(CGColor(gray: 0, alpha: 1))
        ctx.setLineWidth(dick)
        ctx.move(to: CGPoint(x: von ?? links, y: y))
        ctx.addLine(to: CGPoint(x: bis ?? (links + innen), y: y))
        ctx.strokePath()
    }

    func kasten(_ r: CGRect) {
        ctx.setStrokeColor(CGColor(gray: 0, alpha: 1))
        ctx.setLineWidth(0.6)
        ctx.stroke(r)
    }

    /// Text an beliebiger Stelle in der aktuellen Zeile (ohne Vorschub); gibt die Höhe zurück.
    @discardableResult
    func schreibe(_ a: NSAttributedString, x: CGFloat, breite w: CGFloat, dy: CGFloat = 0) -> CGFloat {
        zeichne(a, x: x, y: y + dy, breite: w)
    }

    /// Smiley für eine LEG-Stufe (0 = fast immer … 3 = zu wenig); `an` = ausgewählt (grau gefüllt, kräftig).
    func smiley(_ r: CGRect, stufe: Int, an: Bool = false) {
        let d = min(r.width, r.height)
        let rad = d / 2
        let c = CGPoint(x: r.midX, y: r.midY)
        let kreis = CGRect(x: c.x - rad, y: c.y - rad, width: d, height: d).insetBy(dx: 0.6, dy: 0.6)
        if an {
            ctx.setFillColor(CGColor(gray: 0.8, alpha: 1))
            ctx.fillEllipse(in: kreis)
        }
        let grau: CGFloat = an ? 0 : 0.4
        ctx.setStrokeColor(CGColor(gray: grau, alpha: 1))
        ctx.setFillColor(CGColor(gray: grau, alpha: 1))
        ctx.setLineWidth(an ? 1.4 : 0.8)
        ctx.strokeEllipse(in: kreis)
        let auge = rad * 0.13
        let augenX: [CGFloat] = [-0.35, 0.35]
        for dx in augenX {
            ctx.fillEllipse(in: CGRect(x: c.x + rad * dx - auge, y: c.y - rad * 0.25 - auge, width: auge * 2, height: auge * 2))
        }
        // Mund: lachend, lächelnd, gerade, traurig (y wächst nach unten).
        let kruemmung: [CGFloat] = [0.6, 0.32, 0, -0.32]
        let k = kruemmung[max(0, min(3, stufe))]
        let yEnde = c.y + rad * (k < 0 ? 0.48 : 0.22)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: c.x - rad * 0.45, y: yEnde))
        ctx.addQuadCurve(to: CGPoint(x: c.x + rad * 0.45, y: yEnde), control: CGPoint(x: c.x, y: yEnde + rad * k))
        ctx.strokePath()
        ctx.setLineCap(.butt)
    }

    func kreuz(_ r: CGRect) {
        ctx.setLineWidth(1)
        ctx.move(to: CGPoint(x: r.minX + 3, y: r.minY + 3)); ctx.addLine(to: CGPoint(x: r.maxX - 3, y: r.maxY - 3))
        ctx.move(to: CGPoint(x: r.maxX - 3, y: r.minY + 3)); ctx.addLine(to: CGPoint(x: r.minX + 3, y: r.maxY - 3))
        ctx.strokePath()
    }

    func logo(hoehe h: CGFloat) {
        guard let img = Schulprofil.bild else { return }
        #if os(iOS)
        let w = img.size.width / img.size.height * h
        img.draw(in: CGRect(x: links + innen - w, y: y, width: w, height: h))
        #else
        let w = img.size.width / img.size.height * h
        img.draw(in: CGRect(x: links + innen - w, y: y, width: w, height: h), from: .zero, operation: .sourceOver,
                 fraction: 1, respectFlipped: true, hints: nil)
        #endif
    }

    /// „-/-“ im Text grau setzen (wie im bisherigen Zeugnis).
    static func strichGrau(_ a: NSAttributedString) -> NSAttributedString {
        let m = NSMutableAttributedString(attributedString: a)
        let ns = m.string as NSString
        var r = ns.range(of: "-/-")
        while r.location != NSNotFound {
            m.addAttribute(.foregroundColor, value: PColor.gray, range: r)
            let start = r.location + r.length
            r = ns.range(of: "-/-", options: [], range: NSRange(location: start, length: ns.length - start))
        }
        return m
    }

    /// Fachname links, Note rechts in einem grau hinterlegten Feld (Design wie bisheriges Zeugnis).
    func fachZeile(_ name: NSAttributedString, note: String) {
        let feldH: CGFloat = 17
        let n = Self.text(note, groesse: 10, ausrichtung: .mitte)
        let feldW = max(26, ceil(n.size().width) + 14)
        let wl = innen - feldW - 10
        let h = max(hoehe(name, breite: wl), feldH)
        brauche(h)
        zeichne(name, x: links, y: y + (feldH - hoehe(name, breite: wl)) / 2, breite: wl)
        let r = CGRect(x: links + innen - feldW, y: y, width: feldW, height: feldH)
        ctx.setFillColor(CGColor(gray: 0.88, alpha: 1))
        ctx.fill(r)
        if !note.isEmpty {
            zeichne(n, x: r.minX, y: r.minY + (feldH - hoehe(n, breite: feldW)) / 2, breite: feldW)
        }
        y += h
    }

    /// Unterschriften wie im bisherigen Zeugnis: Name, darunter Funktion, zentriert in zwei Spalten.
    func unterschriftenMitte(_ namen: [(String, String)]) {
        brauche(70)
        y += 34
        let n = CGFloat(namen.count)
        let w = (innen - (n - 1) * 40) / n
        var h: CGFloat = 0
        for (i, (rolle, name)) in namen.enumerated() {
            let x = links + CGFloat(i) * (w + 40)
            h = max(h, zeichne(Self.text(name.isEmpty ? "\n" + rolle : "\(name)\n\(rolle)", groesse: 10.5, ausrichtung: .mitte),
                               x: x, y: y, breite: w))
        }
        y += h
    }

    /// Zwei Linien mit Beschriftung darunter (Kenntnisnahme der Erziehungsberechtigten).
    func kenntnisZeilen(_ beschriftung: [String]) {
        brauche(50)
        y += 30
        let n = CGFloat(beschriftung.count)
        let w = (innen - (n - 1) * 60) / n
        for (i, b) in beschriftung.enumerated() {
            let x = links + CGFloat(i) * (w + 60)
            linie(dick: 0.6, von: x, bis: x + w)
            zeichne(Self.text(b, groesse: 8.5, ausrichtung: .mitte), x: x, y: y + 3, breite: w)
        }
        y += 18
    }

    /// Unterschriftszeilen nebeneinander.
    func unterschriften(_ namen: [(String, String)]) {
        brauche(60)
        y += 34
        let n = CGFloat(namen.count)
        let w = (innen - (n - 1) * 24) / n
        for (i, (rolle, name)) in namen.enumerated() {
            let x = links + CGFloat(i) * (w + 24)
            linie(von: x, bis: x + w)
            zeichne(Self.text(name.isEmpty ? rolle : "\(rolle)\n\(name)", groesse: 9, ausrichtung: .mitte), x: x, y: y + 3, breite: w)
        }
        y += 30
    }
}

// MARK: - Zeugnis-PDF

@MainActor
enum ZeugnisPDF {
    static func pdf(_ inhalte: [ZeugnisInhalt], name: String) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(name.replacingOccurrences(of: "/", with: "-") + ".pdf")
        guard let satz = PDFSatz(url: url) else { return nil }
        for z in inhalte {
            satz.fusszeile = "\(z.name), \(z.titel) \(z.schuljahr)"
            if z.art == .leg { satz.folgeKopf = nil; leg(z, satz); satz.vierSeitig() } else { zeugnis(z, satz) }
        }
        satz.schliessen()
        return url
    }

    /// Kopf des Lernentwicklungsprotokolls.
    private static func kopf(_ z: ZeugnisInhalt, _ s: PDFSatz) {
        s.neuesDokument()
        s.logo(hoehe: 44)
        s.block(PDFSatz.text(z.schule, groesse: 12, fett: true, ausrichtung: .links))
        s.block(PDFSatz.text("Mittelschule · Schuljahr \(z.schuljahr)", groesse: 10, ausrichtung: .links, grau: true))
        s.abstand(26)
        s.block(PDFSatz.text(z.titel.uppercased(), groesse: z.titel.count > 30 ? 14 : 18, fett: true, ausrichtung: .mitte))
        s.abstand(14)
        s.zeile(PDFSatz.text(z.name, groesse: 13, fett: true, ausrichtung: .links),
                PDFSatz.text("Klasse " + z.klasse, groesse: 11, ausrichtung: .links), rechtsBreite: 140)
        s.abstand(6)
        s.linie(dick: 0.8)
        s.abstand(12)
    }

    private static func feld(_ titel: String, _ text: String, _ z: ZeugnisInhalt, _ s: PDFSatz) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let kopf = PDFSatz.text(titel, groesse: 11, fett: true, ausrichtung: .links)
        if t.isEmpty {
            s.block(PDFSatz.text("", groesse: 6), mitDavor: kopf)
        } else {
            s.block(PDFSatz.text(z.absatz(t)), mitDavor: kopf)
        }
        s.abstand(10)
    }

    /// Fließtext mit grauem „-/-“.
    private static func absatz(_ t: String, _ z: ZeugnisInhalt, _ s: PDFSatz, groesse: CGFloat = 10.5) {
        s.block(PDFSatz.strichGrau(PDFSatz.text(z.absatz(t), groesse: groesse, abstand: 3)))
    }

    /// Zeugnis im Aufbau des bisherigen Schulzeugnisses: Kopf zentriert, Text ohne Überschriften,
    /// Fächer ohne Linien, Noten in grau hinterlegten Feldern, Folgeseiten mit Kopfzeile.
    private static func zeugnis(_ z: ZeugnisInhalt, _ s: PDFSatz) {
        let art: String
        switch z.art {
        case .zwischen: art = "Zwischenzeugnisses"
        case .jahres: art = "Jahreszeugnisses"
        case .abschluss: art = "Abschlusszeugnisses"
        case .leg: art = "Protokolls"
        }
        s.folgeKopf = { nr in
            let k = NSMutableAttributedString(attributedString: PDFSatz.text(
                "\(nr). Seite des \(art)" + (z.jahrgang.map { " (Jahrgangsstufe \($0))" } ?? "") + " für ",
                groesse: 10.5, ausrichtung: .links))
            k.append(PDFSatz.text(z.name, groesse: 10.5, fett: true, ausrichtung: .links))
            return k
        }
        s.fusszeile = nil
        s.neuesDokument()
        s.block(PDFSatz.text(z.schule, groesse: 15, ausrichtung: .mitte))
        s.block(PDFSatz.text(z.ortDatum.components(separatedBy: ",").first ?? "", groesse: 9.5, ausrichtung: .mitte))
        s.abstand(14)
        s.zeile(PDFSatz.text("Schuljahr \(z.schuljahr)", groesse: 10.5, ausrichtung: .links),
                PDFSatz.text(z.jahrgang.map { "Jahrgangsstufe \($0)" } ?? "Klasse \(z.klasse)", groesse: 10.5, ausrichtung: .rechts))
        s.abstand(14)
        s.block(PDFSatz.text(z.titel.uppercased(), groesse: z.titel.count > 30 ? 14 : 17, fett: true, ausrichtung: .mitte))
        if let u = z.untertitel { s.block(PDFSatz.text(u, groesse: 11, fett: true, ausrichtung: .mitte)) }
        s.block(PDFSatz.text("für", groesse: 9.5, ausrichtung: .mitte))
        s.block(PDFSatz.text(z.name, groesse: 15, ausrichtung: .mitte))
        if let g = z.geboren, z.art == .abschluss {
            s.block(PDFSatz.text("geboren am \(g)", groesse: 10, ausrichtung: .mitte))
        }
        s.abstand(22)

        let verhalten = [z.sozial, z.lav].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.joined(separator: " ")
        if !verhalten.isEmpty {
            absatz(verhalten, z, s)
            s.abstand(12)
        }

        func gruppe(_ titel: String, _ faecher: [ZeugnisInhalt.Fach]) {
            guard !faecher.isEmpty else { return }
            let kopf = PDFSatz.text(titel, groesse: 11.5, fett: true, ausrichtung: .links)
            // Überschrift nie allein am Seitenende
            let erstes = s.hoehe(PDFSatz.text(faecher[0].name), breite: s.innen - 60) + 30
            s.brauche(s.hoehe(kopf, breite: s.innen) + erstes)
            s.block(kopf)
            s.abstand(12)
            for f in faecher {
                let text = f.text.trimmingCharacters(in: .whitespacesAndNewlines)
                let th = text.isEmpty ? 0 : s.hoehe(PDFSatz.text(z.absatz(text), groesse: 10.5, abstand: 3), breite: s.innen) + 8
                s.brauche(20 + th)
                s.fachZeile(PDFSatz.text(f.name, groesse: 9.5, fett: true, ausrichtung: .links), note: f.note)
                if !text.isEmpty {
                    s.abstand(8)
                    absatz(text, z, s)
                }
                s.abstand(text.isEmpty ? 14 : 12)
            }
            s.abstand(6)
        }
        gruppe("Pflichtfächer", z.faecher.filter { !$0.wahlpflicht })
        let wp = z.faecher.enumerated().filter { $0.element.wahlpflicht }
            .sorted { (Zeugnis.wahlpflicht.contains($0.element.name) ? 0 : 1, $0.offset)
                    < (Zeugnis.wahlpflicht.contains($1.element.name) ? 0 : 1, $1.offset) }
            .map(\.element)
        gruppe("Wahlpflichtfächer", wp)

        let rest = [z.engagement, z.bemerkungen].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if rest.isEmpty {
            if z.strich { s.block(PDFSatz.text("-/-", groesse: 10.5, ausrichtung: .links, grau: true)) }
        } else {
            for t in rest { absatz(t, z, s); s.abstand(6) }
        }

        // Schluss: Gefährdung, Ort/Datum, Unterschriften, Kenntnisnahme, Erläuterung – zusammen unten
        let schluss: CGFloat = 230 + (z.gefaehrdung == nil ? 0 : 30)
        s.brauche(schluss)
        let frei = s.hoehe - s.unten - s.y - schluss
        if frei > 0 { s.abstand(frei) }
        if let g = z.gefaehrdung {
            s.block(PDFSatz.text(g, groesse: 10.5, ausrichtung: .mitte))
            s.abstand(12)
        }
        s.block(PDFSatz.text(z.ortDatum, groesse: 10.5, ausrichtung: .mitte))
        s.unterschriftenMitte([("Schulleiterin/Schulleiter", z.schulleitung), ("Klassenleiterin/Klassenleiter", z.klassenleitung)])
        s.abstand(20)
        if z.art == .zwischen || z.art == .jahres {
            s.block(PDFSatz.text("Kenntnis genommen", groesse: 8.5, ausrichtung: .links))
            s.kenntnisZeilen(["Ort, Datum", "Unterschrift des/der Erziehungsberechtigten"])
        }
        s.abstand(6)
        s.block(PDFSatz.text("Erläuterung zur Bewertung", groesse: 8.5, fett: true, ausrichtung: .mitte))
        s.block(PDFSatz.text("1 = sehr gut; 2 = gut; 3 = befriedigend; 4 = ausreichend; 5 = mangelhaft; 6 = ungenügend\ni. L. = individuelle Leistungsbewertung",
                             groesse: 6.5, ausrichtung: .mitte, abstand: 0.5))
    }

    private static func leg(_ z: ZeugnisInhalt, _ s: PDFSatz) {
        kopf(z, s)
        s.block(PDFSatz.text("Teilnehmende: " + (z.teilnehmende ?? "\(z.name), Erziehungsberechtigte, Klassenleitung"),
                             groesse: 10, ausrichtung: .links))
        s.abstand(10)
        if !z.engagement.isEmpty { feld("Zusätzliches Engagement", z.engagement, z, s) }

        func raster(_ titel: String, _ zeilen: [(id: String, name: String)]) {
            LEGBogenPDF.kopfZeile(titel, s)
            for t in zeilen {
                LEGBogenPDF.zeile(PDFSatz.text(t.name, groesse: 10, ausrichtung: .links),
                                  stufe: z.stufen[t.id].map(Bausteine.legendeIndex), s)
            }
            s.abstand(8)
        }
        raster("Sozialverhalten", Bausteine.sozial.map { ($0.id, $0.name) })
        raster("Lern- und Arbeitsverhalten", Bausteine.lernArbeit.map { ($0.id, $0.name) })
        if !z.sozial.isEmpty || !z.lav.isEmpty {
            feld("Rückmeldung", [z.sozial, z.lav].filter { !$0.isEmpty }.joined(separator: "\n"), z, s)
        }

        s.block(PDFSatz.text("Fächer", fett: true, ausrichtung: .links))
        s.abstand(4)
        for f in z.faecher {
            let ks = Bausteine.kompetenzen[f.fach] ?? []
            let zeilen: [(id: String, name: String)] = ks.isEmpty
                ? (z.stufen[Bausteine.fachID(f.fach)] != nil ? [(Bausteine.fachID(f.fach), "Einschätzung")] : [])
                : ks.enumerated().map { (Bausteine.kompetenzID(f.fach, $0.offset), $0.element) }
            let note = f.note.isEmpty || f.note == "–" ? "" : "Note: \(f.note)"
            if zeilen.isEmpty {
                s.zeile(PDFSatz.text(f.name, groesse: 10, fett: true, ausrichtung: .links),
                        PDFSatz.text(note, groesse: 10, ausrichtung: .rechts))
            } else {
                raster(f.name + (note.isEmpty ? "" : " (\(note))"), zeilen)
                s.abstand(-6)
            }
            if !f.text.isEmpty { s.block(PDFSatz.text(f.text, groesse: 10), einzug: 12) }
            s.abstand(6)
        }
        s.abstand(8)
        if let g = z.gefaehrdung { feld("Gefährdung", g, z, s) }

        s.block(PDFSatz.text("Zielvereinbarung", fett: true, ausrichtung: .links))
        s.abstand(4)
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year()
        let ziele = z.ziele.filter { !$0.ziel.isEmpty }
        if ziele.isEmpty {
            s.abstand(60)
        }
        for (i, ziel) in ziele.enumerated() {
            var t = "Mein Ziel: \(ziel.ziel)"
            if !ziel.weg.isEmpty { t += "\nSo erreiche ich es: \(ziel.weg)" }
            if !ziel.hilfe.isEmpty { t += "\nDabei hilft mir: \(ziel.hilfe)" }
            if let b = ziel.bis { t += "\nÜberprüfung bis: \(b.formatted(df))" }
            s.block(PDFSatz.text(t, groesse: 10, ausrichtung: .links), mitDavor: PDFSatz.text("Ziel \(i + 1)", groesse: 10, fett: true, ausrichtung: .links))
            s.abstand(8)
        }
        s.brauche(120)
        s.abstand(6)
        s.block(PDFSatz.text(z.ortDatum, ausrichtung: .links))
        s.unterschriften([("Schülerin/Schüler", ""), ("Erziehungsberechtigte", ""), ("Klassenleitung", z.klassenleitung)])
    }
}

// MARK: - DIN-A3-Bogen

/// Ordnet A4-Seiten für den Druck auf DIN A3 quer an: je 4 Seiten ein Blatt, mittig gefaltet ergibt einen Bogen.
/// Vorderseite: Seite 4 links, Seite 1 rechts; Rückseite: Seite 2 links, Seite 3 rechts
/// (doppelseitig über die kurze Kante drucken).
enum A3Bogen {
    static func falten(_ a4: URL) -> URL? {
        guard let doc = CGPDFDocument(a4 as CFURL), doc.numberOfPages > 0 else { return nil }
        let url = a4.deletingPathExtension().appendingPathExtension("A3.pdf")
        let a4b: CGFloat = 595, a4h: CGFloat = 842
        var box = CGRect(x: 0, y: 0, width: 2 * a4b, height: a4h)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        let n = doc.numberOfPages
        var start = 1
        while start <= n {
            // Seitennummern im Bogen 1…4 → Seiten im Dokument (fehlende = leer).
            func seite(_ i: Int) -> CGPDFPage? { start + i - 1 <= n ? doc.page(at: start + i - 1) : nil }
            for (links, rechts) in [(4, 1), (2, 3)] {
                ctx.beginPDFPage(nil)
                for (spalte, nr) in [(0, links), (1, rechts)] {
                    guard let p = seite(nr) else { continue }
                    let r = p.getBoxRect(.mediaBox)
                    let skala = min(a4b / r.width, a4h / r.height)
                    ctx.saveGState()
                    ctx.translateBy(x: CGFloat(spalte) * a4b, y: 0)
                    ctx.scaleBy(x: skala, y: skala)
                    ctx.translateBy(x: -r.minX, y: -r.minY)
                    ctx.drawPDFPage(p)
                    ctx.restoreGState()
                }
                ctx.endPDFPage()
            }
            start += 4
        }
        ctx.closePDF()
        return url
    }
}
