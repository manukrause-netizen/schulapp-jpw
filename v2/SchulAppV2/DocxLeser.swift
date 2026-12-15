#if os(macOS)
import AppKit

/// Liest Word-Dateien (.docx) selbst ein – mit Bildern, Tabellen, Listen und Überschriften.
/// Der eingebaute Word-Import von macOS (NSAttributedString) lässt Bilder weg, deshalb dieser Weg
/// für die PDF-Umwandlung beim Austeilen. Nur Bordmittel (ZIP-Leser aus DateiLeser, XMLParser).
enum DocxLeser {
    static func text(_ daten: Data, breite: CGFloat) throws -> NSAttributedString {
        let dateien = try XLSX.zipEintraege(daten) { $0.hasPrefix("word/") }
        guard let dokument = dateien["word/document.xml"] else { throw DateiLeser.Fehler.unlesbar }
        let p = Parser(dateien: dateien, breite: breite)
        let x = XMLParser(data: dokument)
        x.delegate = p
        guard x.parse() || p.aus.length > 0 else { throw DateiLeser.Fehler.unlesbar }
        return p.aus
    }

    // MARK: - Nummerierung (numbering.xml)

    struct Ebene { var format = "bullet"; var text = "•"; var start = 1 }

    final class Nummerierung: NSObject, XMLParserDelegate {
        var abstrakt: [String: [Int: Ebene]] = [:]
        var num: [String: String] = [:]
        private var aktAbstrakt: String?, aktNum: String?, aktEbene: Int?

        static func lesen(_ d: Data?) -> Nummerierung {
            let n = Nummerierung()
            if let d { let x = XMLParser(data: d); x.delegate = n; x.parse() }
            return n
        }

        func parser(_ parser: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String] = [:]) {
            switch e {
            case "w:abstractNum": aktAbstrakt = a["w:abstractNumId"]
            case "w:lvl": aktEbene = Int(a["w:ilvl"] ?? "0"); if let ab = aktAbstrakt, let l = aktEbene { abstrakt[ab, default: [:]][l] = Ebene() }
            case "w:numFmt": setze { $0.format = a["w:val"] ?? "bullet" }
            case "w:lvlText": setze { $0.text = a["w:val"] ?? "" }
            case "w:start": setze { $0.start = Int(a["w:val"] ?? "1") ?? 1 }
            case "w:num": aktNum = a["w:numId"]
            case "w:abstractNumId": if let n = aktNum { num[n] = a["w:val"] }
            default: break
            }
        }

        func parser(_ parser: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
            switch e {
            case "w:abstractNum": aktAbstrakt = nil
            case "w:lvl": aktEbene = nil
            case "w:num": aktNum = nil
            default: break
            }
        }

        private func setze(_ f: (inout Ebene) -> Void) {
            guard let ab = aktAbstrakt, let l = aktEbene, var e = abstrakt[ab]?[l] else { return }
            f(&e)
            abstrakt[ab]?[l] = e
        }

        func ebene(_ numId: String, _ ilvl: Int) -> Ebene? {
            guard let ab = num[numId] else { return nil }
            return abstrakt[ab]?[ilvl]
        }
    }

    // MARK: - Dokument (document.xml)

    final class Parser: NSObject, XMLParserDelegate {
        let aus = NSMutableAttributedString()
        private let dateien: [String: Data]
        private let breite: CGFloat
        private var bilder: [String: String] = [:]          // rId → Pfad im ZIP
        private var vorab: [String: NSImage] = [:]          // Bilder vor dem Parsen dekodiert
        private let nummerierung: Nummerierung
        private var zaehler: [String: Int] = [:]           // "numId|ebene" → laufende Nummer
        private let grundGroesse: CGFloat
        private let grundSchrift: String?

        // Absatz
        private var absatz = NSMutableAttributedString()
        private var ausrichtung: NSTextAlignment = .natural
        private var einzug: CGFloat = 0
        private var stil = ""
        private var numId: String?, numEbene = 0
        private var imAbsatzPr = false

        // Lauf
        private var fett = false, kursiv = false, unter = false, durch = false
        private var groesse: CGFloat?
        private var farbe: NSColor?
        private var schrift: String?
        private var hochTief = 0
        private var imLaufPr = false
        private var imText = false
        private var ueberspringen = 0                      // mc:Fallback, w:delText, w:instrText …

        // Bild
        private var bildGroesse: CGSize?

        // Tabelle (nur die äußerste wird als Tabelle gesetzt)
        private var tabellenTiefe = 0
        private var tabelle: NSTextTable?
        private var spaltenBreiten: [CGFloat] = []
        private var zeile = -1, spalte = 0
        private var zellSpanne = 1
        private var zellBreite: CGFloat?
        private var zelleHatAbsatz = false
        private var imZellPr = false

        init(dateien: [String: Data], breite: CGFloat) {
            self.dateien = dateien
            self.breite = breite
            nummerierung = Nummerierung.lesen(dateien["word/numbering.xml"])
            var g: CGFloat = 11, s: String?
            if let st = dateien["word/styles.xml"].flatMap({ String(data: $0, encoding: .utf8) }),
               let r = st.range(of: "<w:docDefaults>[\\s\\S]*?</w:docDefaults>", options: .regularExpression) {
                let def = String(st[r])
                if let m = def.range(of: "<w:sz w:val=\"\\d+\"", options: .regularExpression),
                   let v = Double(def[m].filter(\.isNumber)) { g = CGFloat(v / 2) }
                if let m = def.range(of: "w:ascii=\"[^\"]+\"", options: .regularExpression) {
                    s = String(def[m].dropFirst(9).dropLast())
                }
            }
            grundGroesse = g
            grundSchrift = s
            super.init()
            if let rels = dateien["word/_rels/document.xml.rels"] {
                let x = XMLParser(data: rels)
                let r = RelsParser()
                x.delegate = r
                x.parse()
                bilder = r.ziele.mapValues { ziel in
                    ziel.hasPrefix("/") ? String(ziel.dropFirst()) : "word/" + ziel
                }
            }
            // Bilder vorab dekodieren: NSImage mitten im laufenden XMLParser bricht das Parsen ab.
            for pfad in Set(bilder.values) {
                if let d = dateien[pfad], let i = NSImage(data: d) { vorab[pfad] = i }
            }
        }

        // MARK: Schrift

        private func schriftFuer(groesse g: CGFloat, fett f: Bool, kursiv k: Bool, name: String?) -> NSFont {
            var font = name.flatMap { NSFont(name: $0, size: g) } ?? NSFont.systemFont(ofSize: g)
            var traits: NSFontTraitMask = []
            if f { traits.insert(.boldFontMask) }
            if k { traits.insert(.italicFontMask) }
            if !traits.isEmpty { font = NSFontManager.shared.convert(font, toHaveTrait: traits) }
            return font
        }

        private var ueberschrift: Int? {
            let s = stil.lowercased()
            if s.contains("title") || s.contains("titel") { return 0 }
            guard s.contains("heading") || s.contains("berschrift") else { return nil }
            return Int(s.filter(\.isNumber)) ?? 1
        }

        private func laufAttribute() -> [NSAttributedString.Key: Any] {
            var g = groesse ?? grundGroesse
            var f = fett
            if let u = ueberschrift {
                if groesse == nil { g = [0: grundGroesse * 2.2, 1: grundGroesse * 1.6, 2: grundGroesse * 1.35][u] ?? grundGroesse * 1.15 }
                f = true
            }
            if hochTief != 0 { g *= 0.7 }
            var a: [NSAttributedString.Key: Any] = [
                .font: schriftFuer(groesse: g, fett: f, kursiv: kursiv, name: schrift ?? grundSchrift),
                .foregroundColor: farbe ?? NSColor.black,
            ]
            if unter { a[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            if durch { a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if hochTief != 0 { a[.baselineOffset] = hochTief > 0 ? g * 0.5 : -g * 0.25 }
            return a
        }

        private func laufZuruecksetzen() {
            fett = false; kursiv = false; unter = false; durch = false
            groesse = nil; farbe = nil; schrift = nil; hochTief = 0
        }

        private func an(_ a: [String: String]) -> Bool {
            let v = (a["w:val"] ?? "true").lowercased()
            return !(v == "0" || v == "false" || v == "none")
        }

        // MARK: Absatz abschließen

        private func absatzEnde() {
            let p = NSMutableParagraphStyle()
            p.alignment = ausrichtung
            p.paragraphSpacing = ueberschrift != nil ? grundGroesse * 0.6 : grundGroesse * 0.45
            if let u = ueberschrift, u <= 2 { p.paragraphSpacingBefore = grundGroesse * 0.8 }
            p.headIndent = einzug
            p.firstLineHeadIndent = einzug

            if let n = numId, n != "0", let e = nummerierung.ebene(n, numEbene) {
                let schluessel = "\(n)|\(numEbene)"
                let z = (zaehler[schluessel] ?? (e.start - 1)) + 1
                zaehler[schluessel] = z
                // tiefere Ebenen neu beginnen
                for k in zaehler.keys where k.hasPrefix(n + "|") && (Int(k.split(separator: "|").last ?? "") ?? 0) > numEbene {
                    zaehler[k] = nil
                }
                let marke = Self.marke(e, z)
                if !marke.isEmpty {
                    let tiefe = einzug > 0 ? einzug : CGFloat(numEbene + 1) * 18
                    p.headIndent = tiefe
                    p.firstLineHeadIndent = max(0, tiefe - 18)
                    p.tabStops = [NSTextTab(textAlignment: .left, location: tiefe)]
                    p.defaultTabInterval = 18
                    var a = laufAttribute()
                    a[.font] = schriftFuer(groesse: grundGroesse, fett: false, kursiv: false, name: grundSchrift)
                    absatz.insert(NSAttributedString(string: marke + "\t", attributes: a), at: 0)
                }
            }

            if let t = tabelle, tabellenTiefe >= 1, zeile >= 0 {
                let b = NSTextTableBlock(table: t, startingRow: zeile, rowSpan: 1, startingColumn: spalte, columnSpan: zellSpanne)
                b.setBorderColor(NSColor(white: 0.35, alpha: 1))
                b.setWidth(0.5, type: .absoluteValueType, for: .border)
                b.setWidth(3, type: .absoluteValueType, for: .padding)
                b.verticalAlignment = .topAlignment
                if let w = aktuelleZellBreite { b.setValue(w, type: .absoluteValueType, for: .width) }
                p.textBlocks = [b]
                zelleHatAbsatz = true
            }

            absatz.append(NSAttributedString(string: "\n", attributes: laufAttribute()))
            absatz.addAttribute(.paragraphStyle, value: p, range: NSRange(location: 0, length: absatz.length))
            aus.append(absatz)
            absatz = NSMutableAttributedString()
        }

        static func marke(_ e: Ebene, _ z: Int) -> String {
            let wert: String
            switch e.format {
            case "bullet": return e.text.unicodeScalars.contains { $0.value >= 0xF000 } || e.text.isEmpty ? "•" : e.text
            case "none": return ""
            case "lowerLetter": wert = buchstabe(z).lowercased()
            case "upperLetter": wert = buchstabe(z)
            case "lowerRoman": wert = roemisch(z).lowercased()
            case "upperRoman": wert = roemisch(z)
            default: wert = String(z)
            }
            let t = e.text.replacingOccurrences(of: "%[0-9]", with: wert, options: .regularExpression)
            return t.isEmpty ? wert + "." : t
        }

        static func buchstabe(_ z: Int) -> String {
            let b = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
            return String(repeating: String(b[(max(z, 1) - 1) % 26]), count: (max(z, 1) - 1) / 26 + 1)
        }

        static func roemisch(_ z: Int) -> String {
            var n = max(z, 1), s = ""
            for (w, r) in [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"),
                           (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] {
                while n >= w { s += r; n -= w }
            }
            return s
        }

        /// Zellbreite in pt: eigene Breite (tcW) oder aus dem Tabellenraster; zu breite Tabellen auf Seitenbreite skaliert.
        private var aktuelleZellBreite: CGFloat? {
            var w = zellBreite
            if w == nil, spalte < spaltenBreiten.count {
                w = spaltenBreiten[spalte..<min(spaltenBreiten.count, spalte + zellSpanne)].reduce(0, +)
            }
            guard let w else { return nil }
            let summe = spaltenBreiten.reduce(0, +)
            return summe > breite ? w * breite / summe : min(w, breite)
        }

        // MARK: Bild

        private func bild(_ rId: String?) {
            guard let rId, let pfad = bilder[rId], let img = vorab[pfad]?.copy() as? NSImage else { return }
            var g = bildGroesse ?? img.size
            let maxBreite = tabelle != nil ? (aktuelleZellBreite ?? breite / 2) - 8 : breite
            if g.width > maxBreite { g = CGSize(width: maxBreite, height: g.height * maxBreite / g.width) }
            if g.height > 700 { g = CGSize(width: g.width * 700 / g.height, height: 700) }
            img.size = g
            let anhang = NSTextAttachment()
            anhang.attachmentCell = NSTextAttachmentCell(imageCell: img)
            absatz.append(NSAttributedString(attachment: anhang))
            bildGroesse = nil
        }

        // MARK: XMLParserDelegate

        func parser(_ parser: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String] = [:]) {
            if ueberspringen > 0 { ueberspringen += 1; return }
            switch e {
            case "mc:Fallback", "w:delText", "w:instrText", "w:del", "w:footnoteReference", "w:endnoteReference":
                ueberspringen = 1
            case "w:p":
                if absatz.length > 0 { absatzEnde() }      // Absatz in Textfeld innerhalb eines Absatzes
                ausrichtung = .natural; einzug = 0; stil = ""; numId = nil; numEbene = 0
            case "w:pPr": imAbsatzPr = true
            case "w:rPr": imLaufPr = !imAbsatzPr || imLaufPr
            case "w:pStyle": stil = a["w:val"] ?? ""
            case "w:jc":
                switch a["w:val"] ?? "" {
                case "center": ausrichtung = .center
                case "right", "end": ausrichtung = .right
                case "both", "distribute": ausrichtung = .justified
                default: ausrichtung = .natural
                }
            case "w:ind": if imAbsatzPr, let l = Double(a["w:left"] ?? a["w:start"] ?? "") { einzug = CGFloat(l / 20) }
            case "w:numId": numId = a["w:val"]
            case "w:ilvl": numEbene = Int(a["w:val"] ?? "0") ?? 0
            case "w:r": laufZuruecksetzen()
            case "w:b": if imLaufPr && !imAbsatzPr { fett = an(a) }
            case "w:i": if imLaufPr && !imAbsatzPr { kursiv = an(a) }
            case "w:u": if imLaufPr && !imAbsatzPr { unter = an(a) }
            case "w:strike": if imLaufPr && !imAbsatzPr { durch = an(a) }
            case "w:sz": if imLaufPr && !imAbsatzPr, let v = Double(a["w:val"] ?? "") { groesse = CGFloat(v / 2) }
            case "w:color":
                if imLaufPr && !imAbsatzPr, let hex = a["w:val"], hex.count == 6, let v = Int(hex, radix: 16) {
                    farbe = NSColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255,
                                    blue: CGFloat(v & 255) / 255, alpha: 1)
                }
            case "w:rFonts": if imLaufPr && !imAbsatzPr { schrift = a["w:ascii"] ?? schrift }
            case "w:vertAlign":
                if imLaufPr && !imAbsatzPr { hochTief = a["w:val"] == "superscript" ? 1 : a["w:val"] == "subscript" ? -1 : 0 }
            case "w:t": imText = true
            case "w:tab": if !imAbsatzPr { absatz.append(NSAttributedString(string: "\t", attributes: laufAttribute())) }
            case "w:br", "w:cr": absatz.append(NSAttributedString(string: "\u{2028}", attributes: laufAttribute()))
            case "w:noBreakHyphen": absatz.append(NSAttributedString(string: "‑", attributes: laufAttribute()))
            case "w:sym": absatz.append(NSAttributedString(string: "•", attributes: laufAttribute()))
            case "wp:extent":
                if let cx = Double(a["cx"] ?? ""), let cy = Double(a["cy"] ?? "") {
                    bildGroesse = CGSize(width: cx / 12700, height: cy / 12700)
                }
            case "a:blip": bild(a["r:embed"])
            case "v:imagedata": bild(a["r:id"])
            case "w:tbl":
                tabellenTiefe += 1
                if tabellenTiefe == 1 {
                    let t = NSTextTable()
                    t.collapsesBorders = true
                    t.hidesEmptyCells = false
                    t.layoutAlgorithm = .automaticLayoutAlgorithm
                    tabelle = t
                    spaltenBreiten = []
                    zeile = -1
                }
            case "w:gridCol": if tabellenTiefe == 1, let w = Double(a["w:w"] ?? "") { spaltenBreiten.append(CGFloat(w / 20)) }
            case "w:tr": if tabellenTiefe == 1 { zeile += 1; spalte = 0 }
            case "w:tc":
                if tabellenTiefe == 1 { zellSpanne = 1; zellBreite = nil; zelleHatAbsatz = false }
            case "w:tcPr": imZellPr = tabellenTiefe == 1
            case "w:gridSpan": if imZellPr { zellSpanne = max(1, Int(a["w:val"] ?? "1") ?? 1) }
            case "w:tcW":
                if imZellPr, a["w:type"] == "dxa", let w = Double(a["w:w"] ?? ""), w > 0 { zellBreite = CGFloat(w / 20) }
            default: break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters s: String) {
            guard ueberspringen == 0, imText else { return }
            absatz.append(NSAttributedString(string: s, attributes: laufAttribute()))
        }

        func parser(_ parser: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
            if ueberspringen > 0 { ueberspringen -= 1; return }
            switch e {
            case "w:p": absatzEnde()
            case "w:pPr": imAbsatzPr = false; imLaufPr = false
            case "w:rPr": if !imAbsatzPr { imLaufPr = false }
            case "w:t": imText = false
            case "w:tcPr":
                imZellPr = false
            case "w:tc":
                if tabellenTiefe == 1 {
                    if !zelleHatAbsatz { absatzEnde() }
                    spalte += zellSpanne
                    tabelle?.numberOfColumns = max(tabelle?.numberOfColumns ?? 0, spalte)
                }
            case "w:tbl":
                tabellenTiefe -= 1
                if tabellenTiefe == 0 {
                    tabelle = nil
                    zeile = -1
                    // kleiner Abstand nach der Tabelle
                    aus.append(NSAttributedString(string: "\n", attributes: [.font: NSFont.systemFont(ofSize: 4)]))
                }
            default: break
            }
        }
    }

    final class RelsParser: NSObject, XMLParserDelegate {
        var ziele: [String: String] = [:]
        func parser(_ parser: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String] = [:]) {
            if e == "Relationship", let id = a["Id"], let t = a["Target"], a["TargetMode"] != "External" { ziele[id] = t }
        }
    }
}
#endif
