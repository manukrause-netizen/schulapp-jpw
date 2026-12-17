import SwiftUI
import PDFKit

/// Eigene PDF-Vorschau statt QuickLook: QuickLook schloss sich bei erzeugten PDFs oft gleich wieder
/// (Fehlermeldung Manu 17.12.). Zeigt das PDF mit Teilen-Knopf; „Fertig“ schließt.
struct PDFVorschau: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PDFAnzeige(url: url)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(url.deletingPathExtension().lastPathComponent)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: url) { Label("Teilen, drucken oder sichern", systemImage: "square.and.arrow.up") }
                    }
                }
        }
        #if os(macOS)
        .frame(minWidth: 720, idealWidth: 900, minHeight: 600, idealHeight: 900)
        #endif
    }
}

#if os(iOS)
private struct PDFAnzeige: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.displayMode = .singlePageContinuous
        v.document = PDFDocument(url: url)
        return v
    }
    func updateUIView(_ v: PDFView, context: Context) {
        if v.document?.documentURL != url { v.document = PDFDocument(url: url) }
    }
}
#else
private struct PDFAnzeige: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.displayMode = .singlePageContinuous
        v.document = PDFDocument(url: url)
        return v
    }
    func updateNSView(_ v: PDFView, context: Context) {
        if v.document?.documentURL != url { v.document = PDFDocument(url: url) }
    }
}
#endif

extension View {
    /// Ersatz für `.quickLookPreview($url)`: öffnet das PDF in einem eigenen Blatt.
    func pdfVorschau(_ url: Binding<URL?>) -> some View {
        let offen = Binding(get: { url.wrappedValue != nil }, set: { if !$0 { url.wrappedValue = nil } })
        #if os(iOS)
        return fullScreenCover(isPresented: offen) {
            if let u = url.wrappedValue { PDFVorschau(url: u) }
        }
        #else
        return sheet(isPresented: offen) {
            if let u = url.wrappedValue { PDFVorschau(url: u) }
        }
        #endif
    }
}
