import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import PhotosUI
#if os(iOS)
import UIKit
typealias SchulBild = UIImage
#else
import AppKit
typealias SchulBild = NSImage
#endif

/// Schule, Ort und Logo für alle Exporte (Zeugnis, Lehrnachweis, Belehrungen, Notenlisten, Tafelbild).
/// Nichts davon ist fest eingebaut: Jede Schule trägt ihre Angaben unter Einstellungen → Schule ein.
/// Gespeichert in der Sync-Datei (Schule/Ort in `Einstellungen.zeugnis`, Logo in `Einstellungen.schulLogo`),
/// damit Mac und iPad dieselben Angaben haben. Der SyncStore setzt die Werte hier bei jeder Änderung,
/// so können auch PDF-Ansichten ohne Environment darauf zugreifen (wie `Schuljahr.stunden`).
enum Schulprofil {
    static var name = ""
    static var ort = ""
    static var logoDaten: Data? {
        didSet { if logoDaten != oldValue { bild = logoDaten.flatMap { SchulBild(data: $0) } } }
    }
    private(set) static var bild: SchulBild?

    /// Längste Seite des gespeicherten Logos in Pixeln (reicht für den Druck, hält die Sync-Datei klein).
    static let maxPixel = 800

    /// Bilddaten verkleinern und als PNG speichern (Transparenz bleibt erhalten). nil, wenn kein Bild.
    static func aufbereiten(_ daten: Data) -> Data? {
        guard let quelle = CGImageSourceCreateWithData(daten as CFData, nil) else { return nil }
        let opt: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(quelle, 0, opt as CFDictionary) else { return nil }
        let ziel = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(ziel, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, cg, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return ziel as Data
    }
}

/// Logo der Schule in Exporten; ohne Logo bleibt der Platz leer.
struct SchulLogoBild: View {
    var hoehe: CGFloat

    var body: some View {
        if let b = Schulprofil.bild {
            #if os(iOS)
            Image(uiImage: b).resizable().interpolation(.high).scaledToFit().frame(height: hoehe)
            #else
            Image(nsImage: b).resizable().interpolation(.high).scaledToFit().frame(height: hoehe)
            #endif
        }
    }
}

extension SyncStore {
    func setzeSchule(name: String, ort: String) {
        var v = zeugnisVorgaben
        v.schule = name.trimmingCharacters(in: .whitespacesAndNewlines)
        v.ort = ort.trimmingCharacters(in: .whitespacesAndNewlines)
        setzeZeugnisVorgaben(v)
    }

    func setzeSchulLogo(_ daten: Data?) {
        aendern { d in d.einstellungen.schulLogo = daten; d.einstellungen.geaendert = Date() }
    }
}

/// Einstellungen → Schule: Name, Ort und Logo für die Exporte.
struct SchulEinstellungenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var name = ""
    @State private var ort = ""
    @State private var dateiWaehlen = false
    @State private var fotoWahl: PhotosPickerItem?
    @State private var meldung: String?
    @State private var loeschenFragen = false

    var body: some View {
        Form {
            Section {
                TextField("Name der Schule", text: $name, prompt: Text("z. B. Mittelschule Musterstadt"))
                    .onSubmit(speichern)
                TextField("Ort", text: $ort, prompt: Text("z. B. Musterstadt"))
                    .onSubmit(speichern)
            } header: { Text("Schule") } footer: {
                Text("Steht oben auf Zeugnis, Lehrnachweis, Belehrungsnachweis, Notenlisten und Tafelbildern. Der Ort erscheint im Zeugnis bei „Ort, Datum“.")
            }

            Section {
                HStack {
                    Spacer()
                    if let b = Schulprofil.bild, store.doc.einstellungen.schulLogo != nil {
                        #if os(iOS)
                        Image(uiImage: b).resizable().scaledToFit().frame(height: 90)
                        #else
                        Image(nsImage: b).resizable().scaledToFit().frame(height: 90)
                        #endif
                    } else {
                        VStack(spacing: 6) {
                            Image(systemName: "photo.badge.plus").font(.system(size: 34)).foregroundStyle(.secondary)
                            Text("Noch kein Logo").foregroundStyle(.secondary)
                        }
                        .frame(height: 90)
                    }
                    Spacer()
                }
                .padding(.vertical, 6)
                PhotosPicker(selection: $fotoWahl, matching: .images) {
                    Label("Logo aus Fotos wählen …", systemImage: "photo.on.rectangle")
                }
                Button { dateiWaehlen = true } label: {
                    Label("Logo aus Dateien wählen …", systemImage: "folder")
                }
                if store.doc.einstellungen.schulLogo != nil {
                    Button(role: .destructive) { loeschenFragen = true } label: {
                        Label("Logo entfernen", systemImage: "trash")
                    }
                }
                if let m = meldung { Text(m).font(.callout).foregroundStyle(.red) }
            } header: { Text("Logo für Exporte") } footer: {
                Text("PNG mit transparentem Hintergrund sieht am besten aus. Das Logo wird verkleinert und mit der Sync-Datei auf alle deine Geräte übertragen.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Schule")
        .onAppear {
            name = store.zeugnisVorgaben.schule
            ort = store.zeugnisVorgaben.ort
        }
        .onDisappear(perform: speichern)
        .onChange(of: name) { _, _ in speichernSpaeter() }
        .onChange(of: ort) { _, _ in speichernSpaeter() }
        .fileImporter(isPresented: $dateiWaehlen, allowedContentTypes: [.image]) { r in
            guard case .success(let url) = r else { return }
            let zugriff = url.startAccessingSecurityScopedResource()
            defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
            uebernehmen(try? Data(contentsOf: url))
        }
        .onChange(of: fotoWahl) { _, item in
            guard let item else { return }
            Task {
                let d = try? await item.loadTransferable(type: Data.self)
                await MainActor.run { uebernehmen(d); fotoWahl = nil }
            }
        }
        .confirmationDialog("Logo entfernen?", isPresented: $loeschenFragen) {
            Button("Entfernen", role: .destructive) { store.setzeSchulLogo(nil) }
        }
    }

    @State private var speicherTask: Task<Void, Never>?

    private func speichernSpaeter() {
        speicherTask?.cancel()
        speicherTask = Task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled else { return }
            speichern()
        }
    }

    private func speichern() {
        let v = store.zeugnisVorgaben
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let o = ort.trimmingCharacters(in: .whitespacesAndNewlines)
        guard n != v.schule || o != v.ort else { return }
        store.setzeSchule(name: n, ort: o)
    }

    private func uebernehmen(_ daten: Data?) {
        guard let daten, let png = Schulprofil.aufbereiten(daten) else {
            meldung = "Das Bild konnte nicht gelesen werden."
            return
        }
        meldung = nil
        store.setzeSchulLogo(png)
    }
}
