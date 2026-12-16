#if os(iOS)
import SwiftUI
import PDFKit
import PencilKit

/// Stiftzeichnung einer Seite und die Größe der Zeichenfläche, auf die sie sich bezieht.
struct StiftSeite {
    var zeichnung = PKDrawing()
    var flaeche: CGSize = .zero
    var leer: Bool { zeichnung.strokes.isEmpty }

    /// Zeichnung als Bild mit der gewünschten Breite in Pixeln (immer im hellen Modus, damit Schwarz schwarz bleibt).
    func bild(breite: CGFloat) -> CGImage? {
        guard !leer, flaeche.width > 0, flaeche.height > 0 else { return nil }
        var erg: CGImage?
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            erg = zeichnung.image(from: CGRect(origin: .zero, size: flaeche), scale: max(1, breite / flaeche.width)).cgImage
        }
        return erg
    }
}

/// iPad: Schülerarbeit in Apples PDF-Ansicht. Mit dem Finger seitlich blättern und zoomen,
/// mit dem Apple Pencil korrigieren – Werkzeuge über Apples Werkzeugpalette (Stift, Marker, Radierer, Lineal, Farben, Rückgängig).
struct StiftKorrektur: UIViewRepresentable {
    let original: Data
    let name: String
    let seiten: [KorrekturSeite]
    @Binding var zeichnungen: [StiftSeite]
    let geaendert: () -> Void

    func makeCoordinator() -> Koordinator { Koordinator(self) }

    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.backgroundColor = .secondarySystemBackground
        v.displayBox = .mediaBox
        v.displayMode = .singlePage
        v.displayDirection = .horizontal
        v.pageShadowsEnabled = true
        v.pageOverlayViewProvider = context.coordinator
        v.usePageViewController(true, withViewOptions: [UIPageViewController.OptionsKey.interPageSpacing: 24])
        v.document = dokument()
        v.autoScales = true
        context.coordinator.pdfView = v
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Koordinator.seiteGewechselt),
                                               name: .PDFViewPageChanged, object: v)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Koordinator.seiteGewechselt),
                                               name: .PDFViewVisiblePagesChanged, object: v)
        return v
    }

    func updateUIView(_ v: PDFView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ v: PDFView, coordinator: Koordinator) {
        NotificationCenter.default.removeObserver(coordinator)
        coordinator.ausblenden()
    }

    /// PDF bleibt PDF; ein Foto wird für die Anzeige zu einer PDF-Seite.
    private func dokument() -> PDFDocument? {
        if KorrekturDatei.istPDF(name) { return PDFDocument(data: original) }
        guard let s = seiten.first, let seite = PDFPage(image: UIImage(cgImage: s.bild)) else { return nil }
        let doc = PDFDocument()
        doc.insert(seite, at: 0)
        return doc
    }

    final class Koordinator: NSObject, PDFPageOverlayViewProvider, PKCanvasViewDelegate {
        var parent: StiftKorrektur
        weak var pdfView: PDFView?
        let werkzeuge = PKToolPicker()
        private var leinwaende: [Int: PKCanvasView] = [:]

        init(_ parent: StiftKorrektur) { self.parent = parent }

        func pdfView(_ view: PDFView, overlayViewFor page: PDFPage) -> UIView? {
            guard let doc = view.document else { return nil }
            let i = doc.index(for: page)
            if let c = leinwaende[i] { return c }
            let c = PKCanvasView()
            c.backgroundColor = .clear
            c.isOpaque = false
            c.overrideUserInterfaceStyle = .light
            c.drawingPolicy = .pencilOnly          // Finger blättert und zoomt, der Pencil schreibt
            c.isScrollEnabled = false
            if i < parent.zeichnungen.count { c.drawing = parent.zeichnungen[i].zeichnung }
            c.delegate = self
            werkzeuge.addObserver(c)
            werkzeuge.setVisible(true, forFirstResponder: c)
            leinwaende[i] = c
            DispatchQueue.main.async { [weak self] in self?.aktivieren() }
            return c
        }

        func canvasViewDrawingDidChange(_ c: PKCanvasView) {
            guard let i = leinwaende.first(where: { $0.value === c })?.key, i < parent.zeichnungen.count else { return }
            parent.zeichnungen[i] = StiftSeite(zeichnung: c.drawing, flaeche: c.bounds.size)
            parent.geaendert()
        }

        /// Neue Seite eingeblendet: ihre Leinwand übernimmt die Werkzeugpalette.
        func pdfView(_ view: PDFView, willDisplayOverlayView overlayView: UIView, for page: PDFPage) {
            DispatchQueue.main.async { [weak self] in self?.aktivieren() }
        }

        @objc func seiteGewechselt() { aktivieren() }

        /// Die Leinwand der sichtbaren Seite bekommt die Werkzeugpalette. Beim Blättern ist die neue Leinwand
        /// oft noch nicht im Fenster – dann kurz warten und erneut versuchen, sonst verschwindet die Stiftwahl.
        func aktivieren(versuch: Int = 0) {
            guard let v = pdfView, let doc = v.document, let p = v.currentPage,
                  let c = leinwaende[doc.index(for: p)] else { return }
            werkzeuge.setVisible(true, forFirstResponder: c)
            if c.window != nil, c.isFirstResponder || c.becomeFirstResponder() { return }
            guard versuch < 15 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.aktivieren(versuch: versuch + 1) }
        }

        func ausblenden() {
            for c in leinwaende.values {
                werkzeuge.setVisible(false, forFirstResponder: c)
                werkzeuge.removeObserver(c)
                c.resignFirstResponder()
            }
        }
    }
}
#endif
