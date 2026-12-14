import Foundation
import SwiftUI

extension SyncCrypto.Key: @unchecked Sendable {}

/// Hält alle Daten der App und gleicht sie mit der verschlüsselten Sync-Datei
/// im gewählten ByCS-Drive-Ordner ab (Dateien-App bzw. Finder).
///
/// Ablauf beim Abgleich: Datei lesen → entschlüsseln → mit dem lokalen Stand zusammenführen
/// → nur bei Unterschieden verschlüsselt zurückschreiben. Eine lokale, ebenfalls verschlüsselte
/// Kopie sorgt dafür, dass die App auch ohne Internet funktioniert.
@MainActor
final class SyncStore: ObservableObject {
    enum Zustand: Equatable { case startet, einrichten, bereit }

    @Published private(set) var doc = SyncDocument() {
        didSet {
            // Eigene Stundenzeiten aus der Sync-Datei übernehmen.
            let z = doc.einstellungen.stundenzeiten.map { $0.map { (beginn: $0.beginn, ende: $0.ende) } }
            Schuljahr.stunden = (z?.isEmpty == false ? z : nil) ?? Schuljahr.standardStunden
            Schuljahr.pausen = doc.einstellungen.pausen ?? Schuljahr.standardPausen
            FachFarbe.eigene = doc.einstellungen.fachFarben ?? [:]
        }
    }
    @Published private(set) var zustand: Zustand = .startet
    @Published private(set) var syncLaeuft = false
    @Published private(set) var letzterSync: Date?
    @Published private(set) var syncFehler: String?
    @Published private(set) var ordnerName: String?
    /// Zeugnisbausteine aus edoop (Datei im SchulApp-Ordner, nicht im Repository).
    @Published private(set) var edoopKatalog: EdoopKatalog?

    nonisolated static let dateiname = "SchulApp.sync"
    private static let bookmarkKey = "v2.syncOrdner"
    private static let passwortKey = "syncPasswort"

    private var passwort = ""
    private var key: SyncCrypto.Key?
    private var ordner: URL?
    private var geplant: Task<Void, Never>?

    // MARK: Start

    func start() async {
        guard zustand == .startet else { return }
        Keychain.entfernen("webdav")   // Eintrag aus dem ersten WebDAV-Test entfernen
        passwort = Keychain.get(Self.passwortKey)
        guard !passwort.isEmpty, let url = Self.ordnerAusLesezeichen() else {
            zustand = .einrichten
            return
        }
        ordner = url
        ordnerName = url.lastPathComponent
        await lokalLaden()
        zustand = .bereit
        await sync()
        await edoopLaden()
    }

    // MARK: edoop-Bausteine

    /// Liest „edoop-bausteine.json“ aus dem SchulApp-Ordner (sonst die lokale Kopie).
    func edoopLaden() async {
        let ordner = self.ordner
        let lokal = Self.lokaleEdoopDatei
        let k = await Task.detached { () -> EdoopKatalog? in
            var daten: Data?
            if let ordner {
                let ok = ordner.startAccessingSecurityScopedResource()
                defer { if ok { ordner.stopAccessingSecurityScopedResource() } }
                daten = try? Self.lesen(ordner.appendingPathComponent(EdoopKatalog.dateiname))
                if let daten { try? daten.write(to: lokal, options: .atomic) }
            }
            if daten == nil { daten = try? Data(contentsOf: lokal) }
            return daten.flatMap { try? JSONDecoder().decode(EdoopKatalog.self, from: $0) }
        }.value
        if let k { edoopKatalog = k }
    }

    /// Übernimmt eine gewählte Datei in den SchulApp-Ordner (damit auch das iPad sie hat).
    func edoopImportieren(_ url: URL) async throws {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        let daten = try Data(contentsOf: url)
        _ = try JSONDecoder().decode(EdoopKatalog.self, from: daten)
        if let ordner {
            let o = ordner.startAccessingSecurityScopedResource()
            defer { if o { ordner.stopAccessingSecurityScopedResource() } }
            try Self.schreiben(daten, nach: ordner.appendingPathComponent(EdoopKatalog.dateiname), neu: false)
        }
        try daten.write(to: Self.lokaleEdoopDatei, options: .atomic)
        await edoopLaden()
    }

    nonisolated private static var lokaleEdoopDatei: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SchulAppV2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(EdoopKatalog.dateiname)
    }

    // MARK: Einrichtung

    /// Prüft, ob im Ordner schon eine Sync-Datei liegt (z. B. vom anderen Gerät).
    nonisolated static func hatSyncDatei(in ordner: URL) async -> Bool {
        await Task.detached {
            let ok = ordner.startAccessingSecurityScopedResource()
            defer { if ok { ordner.stopAccessingSecurityScopedResource() } }
            return (try? lesen(ordner.appendingPathComponent(dateiname))) != nil
        }.value
    }

    /// Richtet den Sync ein. Wirft einen Fehler, wenn das Passwort nicht zur vorhandenen Datei passt.
    func einrichten(ordner url: URL, passwort pw: String) async throws {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        let lesezeichen = try url.bookmarkData(options: Self.erstellOptionen, includingResourceValuesForKeys: nil, relativeTo: nil)

        let alterOrdner = ordner, altesPasswort = passwort, alterKey = key
        ordner = url
        passwort = pw
        key = nil   // neues Passwort oder neuer Ordner: Schlüssel neu ableiten

        await sync()
        if let fehler = syncFehler {
            ordner = alterOrdner; passwort = altesPasswort; key = alterKey
            throw NSError(domain: "SchulApp", code: 1, userInfo: [NSLocalizedDescriptionKey: fehler])
        }
        UserDefaults.standard.set(lesezeichen, forKey: Self.bookmarkKey)
        Keychain.set(pw, for: Self.passwortKey)
        ordnerName = url.lastPathComponent
        zustand = .bereit
        lokalSpeichern()
    }

    /// Zurück zur Einrichtung (anderer Ordner oder anderes Gerät). Die Daten bleiben erhalten.
    func neuEinrichten() {
        geplant?.cancel()
        zustand = .einrichten
    }

    // MARK: Ändern

    /// Ändert die Daten, speichert lokal und gleicht kurz danach mit dem ByCS-Drive ab.
    func aendern(_ f: (inout SyncDocument) -> Void) {
        f(&doc)
        lokalSpeichern()
        geplant?.cancel()
        geplant = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.sync()
        }
    }

    func speichere<T: SyncRecord>(_ r: T, in pfad: WritableKeyPath<SyncDocument, [T]>) {
        var neu = r
        neu.geaendert = Date()
        aendern { d in
            if let i = d[keyPath: pfad].firstIndex(where: { $0.id == neu.id }) { d[keyPath: pfad][i] = neu }
            else { d[keyPath: pfad].append(neu) }
        }
    }

    func loesche<T: SyncRecord>(_ r: T, in pfad: WritableKeyPath<SyncDocument, [T]>) {
        var weg = r
        weg.geloescht = true
        speichere(weg, in: pfad)
    }

    // MARK: Abgleich

    func sync() async {
        guard let ordner, !passwort.isEmpty, !syncLaeuft else { return }
        syncLaeuft = true
        defer { syncLaeuft = false }
        let pw = passwort, k = key, lokal = doc
        do {
            let (zusammen, neuerKey) = try await Task.detached { () throws -> (SyncDocument, SyncCrypto.Key) in
                let ok = ordner.startAccessingSecurityScopedResource()
                defer { if ok { ordner.stopAccessingSecurityScopedResource() } }
                let datei = ordner.appendingPathComponent(Self.dateiname)
                var key = k
                var entfernt: SyncDocument?
                if let daten = try Self.lesen(datei) {
                    let (plain, kk) = try SyncCrypto.decrypt(daten, password: pw, known: key)
                    key = kk
                    let d = try SyncDocument.decoder().decode(SyncDocument.self, from: plain)
                    guard d.format == SyncDocument.currentFormat else { throw SyncCrypto.Failure.notASyncFile }
                    entfernt = d
                }
                let schluessel = try key ?? SyncCrypto.newKey(password: pw)
                let zusammen = entfernt.map { SyncDocument.merge($0, lokal) } ?? lokal
                if entfernt != zusammen {
                    let plain = try SyncDocument.encoder().encode(zusammen)
                    try Self.schreiben(try SyncCrypto.encrypt(plain, with: schluessel), nach: datei, neu: entfernt == nil)
                }
                return (zusammen, schluessel)
            }.value
            key = neuerKey
            // Während des Abgleichs Geändertes bleibt erhalten.
            let vorher = doc
            doc = SyncDocument.merge(zusammen, vorher)
            letzterSync = Date()
            syncFehler = nil
            lokalSpeichern()
            if doc != zusammen { aendern { _ in } }
        } catch let e as SyncCrypto.Failure {
            syncFehler = e.localizedDescription
        } catch let e as CocoaError where e.code == .fileWriteFileExists {
            syncFehler = "Auf einem anderen Gerät wurde gerade eine Sync-Datei angelegt. Bitte gleich noch einmal synchronisieren."
        } catch {
            syncFehler = "Abgleich mit dem ByCS-Drive fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    // MARK: Dateien

    nonisolated static func lesen(_ url: URL) throws -> Data? {
        var fehler: NSError?
        var ergebnis: Result<Data?, Error> = .success(nil)
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &fehler) { u in
            if FileManager.default.fileExists(atPath: u.path) {
                ergebnis = Result { Optional(try Data(contentsOf: u)) }
            }
        }
        if let fehler { throw fehler }
        return try ergebnis.get()
    }

    /// Schreibt die Datei. Ist sie neu, wird nie eine (vielleicht noch nicht geladene) Datei überschrieben.
    nonisolated static func schreiben(_ daten: Data, nach url: URL, neu: Bool) throws {
        var fehler: NSError?
        var schreibFehler: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: neu ? [] : .forReplacing, error: &fehler) { u in
            do { try daten.write(to: u, options: neu ? [.withoutOverwriting] : [.atomic]) } catch { schreibFehler = error }
        }
        if let e = fehler ?? schreibFehler { throw e }
    }

    private static var lokaleDatei: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SchulAppV2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("lokal.sync")
    }

    private func lokalSpeichern() {
        guard let key, let plain = try? SyncDocument.encoder().encode(doc),
              let enc = try? SyncCrypto.encrypt(plain, with: key) else { return }
        #if os(iOS)
        try? enc.write(to: Self.lokaleDatei, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try? enc.write(to: Self.lokaleDatei, options: .atomic)
        #endif
    }

    private func lokalLaden() async {
        let pw = passwort
        guard let daten = try? Data(contentsOf: Self.lokaleDatei) else { return }
        let r = await Task.detached { () -> (SyncDocument, SyncCrypto.Key)? in
            guard let r = try? SyncCrypto.decrypt(daten, password: pw, known: nil),
                  let d = try? SyncDocument.decoder().decode(SyncDocument.self, from: r.plain) else { return nil }
            return (d, r.key)
        }.value
        if let r { doc = r.0; key = r.1 }
    }

    // MARK: Lesezeichen

    #if os(macOS)
    private static let erstellOptionen: URL.BookmarkCreationOptions = [.withSecurityScope]
    private static let aufloeseOptionen: URL.BookmarkResolutionOptions = [.withSecurityScope]
    #else
    private static let erstellOptionen: URL.BookmarkCreationOptions = []
    private static let aufloeseOptionen: URL.BookmarkResolutionOptions = []
    #endif

    private static func ordnerAusLesezeichen() -> URL? {
        guard let daten = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var veraltet = false
        guard let url = try? URL(resolvingBookmarkData: daten, options: aufloeseOptionen,
                                 relativeTo: nil, bookmarkDataIsStale: &veraltet) else { return nil }
        if veraltet {
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            if let neu = try? url.bookmarkData(options: erstellOptionen, includingResourceValuesForKeys: nil, relativeTo: nil) {
                UserDefaults.standard.set(neu, forKey: bookmarkKey)
            }
        }
        return url
    }
}
