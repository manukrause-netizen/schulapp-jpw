import SwiftUI
import PDFKit

/// Eigene PDF-Vorschau statt QuickLook: QuickLook schloss sich bei erzeugten PDFs oft gleich wieder
/// (Fehlermeldung Manu 17.12.). Zeigt das PDF mit Teilen-Knopf; „Fertig“ schließt.
struct PDFVorschau: View {
    let url: URL
    /// Schließen, wenn die Vorschau außerhalb von SwiftUI (UIKit) gezeigt wird.
    var schliessen: (() -> Void)? = nil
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
                    ToolbarItem(placement: .confirmationAction) { Button("Fertig") { if let schliessen { schliessen() } else { dismiss() } } }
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

#if os(iOS)
/// iPad: Die Vorschau wird direkt über UIKit auf dem obersten Fenster gezeigt. So kann sie kein
/// Neuaufbau der SwiftUI-Oberfläche (Abgleich, Mail-Zähler …) mehr schließen.
@MainActor enum PDFFenster {
    static func zeigen(_ url: URL) {
        let szenen = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let szene = szenen.first { $0.activationState == .foregroundActive } ?? szenen.first
        guard let fenster = szene?.windows.first(where: \.isKeyWindow) ?? szene?.windows.first,
              var oben = fenster.rootViewController else { return }
        while let p = oben.presentedViewController, !p.isBeingDismissed { oben = p }
        var host: UIViewController?
        let vorschau = PDFVorschau(url: url) { host?.dismiss(animated: true) }
        let h = UIHostingController(rootView: vorschau)
        h.modalPresentationStyle = .fullScreen
        host = h
        oben.present(h, animated: true)
    }
}
#endif

extension View {
    /// Ersatz für `.quickLookPreview($url)`: öffnet das PDF in einer eigenen Vorschau.
    @ViewBuilder func pdfVorschau(_ url: Binding<URL?>) -> some View {
        #if os(iOS)
        self.onChange(of: url.wrappedValue) { _, u in
            guard let u else { return }
            PDFFenster.zeigen(u)
            url.wrappedValue = nil
        }
        #else
        let offen = Binding(get: { url.wrappedValue != nil }, set: { if !$0 { url.wrappedValue = nil } })
        self.sheet(isPresented: offen) {
            if let u = url.wrappedValue { PDFVorschau(url: u) }
        }
        #endif
    }
}
