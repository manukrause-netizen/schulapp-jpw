import SwiftUI
import PDFKit
import ImageIO
import UniformTypeIdentifiers

// MARK: - Marken (Korrekturzeichen), Koordinaten relativ zur Seite (0…1)

struct Strich: Identifiable {
    let id = UUID()
    var punkte: [CGPoint]
    var farbe: Color
    var marker: Bool
}

struct Beschriftung: Identifiable {
    let id = UUID()
    var ort: CGPoint
    var text: String
    var farbe: Color
    /// Sticker werden größer gezeichnet.
    var sticker: Bool
}

struct SeitenMarken {
    var striche: [Strich] = []
    var texte: [Beschriftung] = []
    var leer: Bool { striche.isEmpty && texte.isEmpty }
}

/// Eine Seite der Schülerarbeit.
struct KorrekturSeite: Identifiable {
    let id = UUID()
    let bild: CGImage
    /// Größe der Seite in Punkten (PDF) bzw. Pixeln (Foto).
    let groesse: CGSize
}

/// Zeichnet die Marken einer Seite in der gegebenen Größe.
struct MarkenEbene: View {
    let marken: SeitenMarken
    var aktuell: Strich? = nil

    var body: some View {
        Canvas { ctx, size in
            for s in marken.striche + (aktuell.map { [$0] } ?? []) {
                guard let p0 = s.punkte.first else { continue }
                var path = Path()
                path.move(to: CGPoint(x: p0.x * size.width, y: p0.y * size.height))
                if s.punkte.count == 1 {
                    path.addLine(to: CGPoint(x: p0.x * size.width + 0.5, y: p0.y * size.height + 0.5))
                }
                for p in s.punkte.dropFirst() { path.addLine(to: CGPoint(x: p.x * size.width, y: p.y * size.height)) }
                let breite = size.width * (s.marker ? 0.022 : 0.0035)
                ctx.stroke(path, with: .color(s.marker ? s.farbe.opacity(0.35) : s.farbe),
                           style: StrokeStyle(lineWidth: breite, lineCap: .round, lineJoin: .round))
            }
            for t in marken.texte {
                let groesse = size.width * (t.sticker ? 0.055 : 0.028)
                let text = Text(t.text).font(.system(size: groesse, weight: t.sticker ? .bold : .medium)).foregroundColor(t.farbe)
                ctx.draw(text, at: CGPoint(x: t.ort.x * size.width, y: t.ort.y * size.height), anchor: .leading)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Laden und Speichern

enum KorrekturDatei {
    static func istPDF(_ name: String) -> Bool { name.lowercased().hasSuffix(".pdf") }
    static func istBild(_ name: String) -> Bool {
        ["jpg", "jpeg", "png", "heic", "heif"].contains((name as NSString).pathExtension.lowercased())
    }
    static func unterstuetzt(_ name: String) -> Bool { istPDF(name) || istBild(name) }

    static func seiten(aus daten: Data, name: String) -> [KorrekturSeite] {
        if istPDF(name) {
            guard let doc = PDFDocument(data: daten) else { return [] }
            return (0..<doc.pageCount).compactMap { i in
                guard let p = doc.page(at: i) else { return nil }
                let r = p.bounds(for: .mediaBox)
                let gedreht = p.rotation % 180 != 0
                let g = gedreht ? CGSize(width: r.height, height: r.width) : r.size
                let faktor = 1800 / max(g.width, 1)
                let vorschau = p.thumbnail(of: CGSize(width: g.width * faktor, height: g.height * faktor), for: .mediaBox)
                #if os(macOS)
                guard let cg = vorschau.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
                #else
                guard let cg = vorschau.cgImage else { return nil }
                #endif
                return KorrekturSeite(bild: cg, groesse: g)
            }
        }
        guard let src = CGImageSourceCreateWithData(daten as CFData, nil) else { return [] }
        let opt: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                    kCGImageSourceThumbnailMaxPixelSize: 2400]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opt as CFDictionary) else { return [] }
        return [KorrekturSeite(bild: cg, groesse: CGSize(width: cg.width, height: cg.height))]
    }

    /// Korrigierte Fassung im Format des Originals (PDF bleibt PDF, Foto bleibt Foto).
    @MainActor
    /// `stiftBilder`: Apple-Pencil-Zeichnung je Seite (iPad), wird über die Seite gelegt.
    static func ergebnis(original: Data, name: String, seiten: [KorrekturSeite], marken: [SeitenMarken],
                         stiftBilder: [CGImage?] = []) -> (Data, String)? {
        if istPDF(name) {
            guard let doc = PDFDocument(data: original) else { return nil }
            let daten = NSMutableData()
            guard let consumer = CGDataConsumer(data: daten as CFMutableData),
                  let ctx = CGContext(consumer: consumer, mediaBox: nil, nil) else { return nil }
            for i in 0..<doc.pageCount {
                guard let p = doc.page(at: i) else { continue }
                let g = i < seiten.count ? seiten[i].groesse : p.bounds(for: .mediaBox).size
                var box = CGRect(origin: .zero, size: g)
                let info = [kCGPDFContextMediaBox as String: Data(bytes: &box, count: MemoryLayout<CGRect>.size)] as CFDictionary
                ctx.beginPDFPage(info)
                ctx.saveGState()
                p.draw(with: .mediaBox, to: ctx)
                ctx.restoreGState()
                if i < marken.count, !marken[i].leer {
                    let r = ImageRenderer(content: MarkenEbene(marken: marken[i]).frame(width: g.width, height: g.height))
                    r.render { _, zeichne in zeichne(ctx) }
                }
                if i < stiftBilder.count, let sb = stiftBilder[i] {
                    ctx.draw(sb, in: CGRect(origin: .zero, size: g))
                }
                ctx.endPDFPage()
            }
            ctx.closePDF()
            return (daten as Data, "application/pdf")
        }
        guard let s = seiten.first else { return nil }
        let w = CGFloat(s.bild.width), h = CGFloat(s.bild.height)
        let ansicht = ZStack {
            Image(decorative: s.bild, scale: 1).resizable().frame(width: w, height: h)
            MarkenEbene(marken: marken.first ?? SeitenMarken()).frame(width: w, height: h)
            if let sb = stiftBilder.first ?? nil {
                Image(decorative: sb, scale: 1).resizable().frame(width: w, height: h)
            }
        }
        .frame(width: w, height: h)
        let r = ImageRenderer(content: ansicht)
        r.scale = 1
        guard let cg = r.cgImage else { return nil }
        let ext = (name as NSString).pathExtension.lowercased()
        let typ: UTType = ext == "png" ? .png : (ext == "heic" || ext == "heif") ? .heic : .jpeg
        let daten = NSMutableData()
        guard let ziel = CGImageDestinationCreateWithData(daten as CFMutableData, typ.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(ziel, cg, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(ziel) else { return nil }
        return (daten as Data, typ.preferredMIMEType ?? "image/jpeg")
    }
}

// MARK: - Editor

enum KorrekturWerkzeug: String, CaseIterable, Identifiable {
    case hand = "Blättern", stift = "Stift", marker = "Marker", radierer = "Radierer", text = "Text", sticker = "Sticker"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .hand: return "hand.raised"
        case .stift: return "pencil.tip"
        case .marker: return "highlighter"
        case .radierer: return "eraser"
        case .text: return "textformat"
        case .sticker: return "star.bubble"
        }
    }
}

/// Seiten einer Arbeit mit Zeichenfläche.
struct KorrekturFlaeche: View {
    let seiten: [KorrekturSeite]
    @Binding var marken: [SeitenMarken]
    @Binding var verlauf: [[SeitenMarken]]
    let werkzeug: KorrekturWerkzeug
    let farbe: Color
    let sticker: String
    @State private var aktuell: (seite: Int, strich: Strich)?
    @State private var textOrt: (seite: Int, ort: CGPoint)?
    @State private var textEingabe = ""
    @State private var zoom: CGFloat = 1
    /// Aktuell sichtbare Seite (Blättern durch seitliches Wischen).
    @State private var seite: Int? = 0

    private func merken() { verlauf.append(marken); if verlauf.count > 50 { verlauf.removeFirst() } }

    private var aktuelleSeite: Int { min(max(seite ?? 0, 0), max(seiten.count - 1, 0)) }

    private func blaettern(_ schritt: Int) {
        let ziel = min(max(aktuelleSeite + schritt, 0), max(seiten.count - 1, 0))
        withAnimation(.easeInOut(duration: 0.25)) { seite = ziel }
    }

    var body: some View {
        GeometryReader { geo in
            // Seiten liegen nebeneinander und werden seitlich gewischt (wie in Bücher/Dateien).
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(seiten.indices, id: \.self) { i in
                        seitenAnsicht(i, platz: geo.size)
                            .frame(width: geo.size.width, height: geo.size.height)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $seite)
            // Beim Zeichnen nicht blättern; bei Zoom > 100 % schiebt man die Seite, geblättert wird über die Pfeile.
            .scrollDisabled(werkzeug != .hand || zoom > 1)
        }
        .background(Color.secondary.opacity(0.12))
        .onChange(of: seiten.first?.id) { seite = 0 }
        .overlay(alignment: .bottom) {
            if seiten.count > 1 {
                HStack(spacing: 4) {
                    Button { blaettern(-1) } label: { Image(systemName: "chevron.left") }
                        .disabled(aktuelleSeite == 0)
                    Text("Seite \(aktuelleSeite + 1) / \(seiten.count)")
                        .font(.caption.monospacedDigit()).frame(minWidth: 78)
                    Button { blaettern(1) } label: { Image(systemName: "chevron.right") }
                        .disabled(aktuelleSeite >= seiten.count - 1)
                }
                .buttonStyle(.borderless)
                .padding(8)
                .background(.regularMaterial, in: Capsule())
                .padding(12)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 4) {
                Button { zoom = max(0.5, zoom - 0.25) } label: { Image(systemName: "minus.magnifyingglass") }
                Text("\(Int(zoom * 100)) %").font(.caption.monospacedDigit()).frame(width: 46)
                Button { zoom = min(3, zoom + 0.25) } label: { Image(systemName: "plus.magnifyingglass") }
            }
            .buttonStyle(.borderless)
            .padding(8)
            .background(.regularMaterial, in: Capsule())
            .padding(12)
        }
        .alert("Text einfügen", isPresented: Binding(get: { textOrt != nil }, set: { if !$0 { textOrt = nil } })) {
            TextField("Text", text: $textEingabe)
            Button("Einfügen") {
                if let o = textOrt, !textEingabe.trimmingCharacters(in: .whitespaces).isEmpty {
                    merken()
                    marken[o.seite].texte.append(Beschriftung(ort: o.ort, text: textEingabe, farbe: farbe, sticker: false))
                }
                textEingabe = ""; textOrt = nil
            }
            Button("Abbrechen", role: .cancel) { textEingabe = ""; textOrt = nil }
        }
    }

    /// Eine Seite: 100 % = Seitenbreite; nach unten scrollen, bei Zoom > 100 % auch seitlich schieben.
    @ViewBuilder private func seitenAnsicht(_ i: Int, platz: CGSize) -> some View {
        let s = seiten[i]
        let breite = max(200, (platz.width - 32) * zoom)
        let hoehe = breite * s.groesse.height / max(s.groesse.width, 1)
        let achsen: Axis.Set = zoom > 1 ? [.vertical, .horizontal] : [.vertical]
        ScrollView(achsen) {
            ZStack {
                Image(decorative: s.bild, scale: 1).resizable().interpolation(.high)
                MarkenEbene(marken: i < marken.count ? marken[i] : SeitenMarken(),
                            aktuell: aktuell?.seite == i ? aktuell?.strich : nil)
                if werkzeug != .hand {
                    Color.clear.contentShape(Rectangle())
                        .gesture(geste(seite: i, groesse: CGSize(width: breite, height: hoehe)))
                }
            }
            .frame(width: breite, height: hoehe)
            .background(Color.white)
            .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
            .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 64)
            .frame(minWidth: platz.width)
        }
        .scrollDisabled(werkzeug != .hand)
    }

    private func normiert(_ p: CGPoint, _ g: CGSize) -> CGPoint {
        CGPoint(x: min(max(p.x / g.width, 0), 1), y: min(max(p.y / g.height, 0), 1))
    }

    private func geste(seite i: Int, groesse g: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { v in
                let p = normiert(v.location, g)
                switch werkzeug {
                case .stift, .marker:
                    if aktuell?.seite == i { aktuell?.strich.punkte.append(p) }
                    else { aktuell = (i, Strich(punkte: [p], farbe: werkzeug == .marker ? .yellow : farbe, marker: werkzeug == .marker)) }
                case .radierer:
                    radieren(seite: i, bei: p)
                default: break
                }
            }
            .onEnded { v in
                let p = normiert(v.location, g)
                switch werkzeug {
                case .stift, .marker:
                    if let a = aktuell, a.seite == i { merken(); marken[i].striche.append(a.strich) }
                    aktuell = nil
                case .text:
                    textOrt = (i, p)
                case .sticker:
                    merken()
                    marken[i].texte.append(Beschriftung(ort: p, text: sticker, farbe: farbe, sticker: true))
                default: break
                }
            }
    }

    private func radieren(seite i: Int, bei p: CGPoint) {
        let r: CGFloat = 0.02
        let alt = marken
        marken[i].striche.removeAll { s in s.punkte.contains { hypot($0.x - p.x, $0.y - p.y) < r } }
        marken[i].texte.removeAll { t in t.ort.y > p.y - 0.03 && t.ort.y < p.y + 0.03 && p.x > t.ort.x - 0.02 && p.x < t.ort.x + 0.25 }
        if alt[i].striche.count != marken[i].striche.count || alt[i].texte.count != marken[i].texte.count {
            verlauf.append(alt)
        }
    }
}
