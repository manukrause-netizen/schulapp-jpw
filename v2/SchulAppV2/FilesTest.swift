import Foundation

/// Ersatzweg: Sync-Datei in einem Ordner, den die Lehrkraft in der Dateien-App (bzw. im Finder) auswählt,
/// z. B. im Speicherort der ByCS-Drive-App. Schreibt, liest und löscht eine Testdatei.
enum FilesTest {
    static func run(folder: URL, syncPassword: String) -> [String] {
        var log: [String] = []
        let ok = folder.startAccessingSecurityScopedResource()
        defer { if ok { folder.stopAccessingSecurityScopedResource() } }
        log.append("Ordner: \(folder.path)" + (ok ? "" : " (ohne Sicherheitsfreigabe)"))

        let file = folder.appendingPathComponent("sync-test.sync")
        let sample = SyncTest.sampleJSON()
        let coordinator = NSFileCoordinator()
        var err: NSError?

        do {
            let enc = try SyncCrypto.encrypt(sample, password: syncPassword)
            var writeError: Error?
            coordinator.coordinate(writingItemAt: file, options: .forReplacing, error: &err) { url in
                do { try enc.write(to: url, options: .atomic) } catch { writeError = error }
            }
            if let e = err ?? writeError as NSError? { log.append("✗ Schreiben: \(e.localizedDescription)"); return log }
            log.append("✓ Verschlüsselte Testdatei geschrieben (\(enc.count) Byte)")

            var readData: Data?
            coordinator.coordinate(readingItemAt: file, options: [], error: &err) { url in
                readData = try? Data(contentsOf: url)
            }
            if let e = err { log.append("✗ Lesen: \(e.localizedDescription)"); return log }
            guard let readData else { log.append("✗ Lesen: keine Daten"); return log }
            let plain = try SyncCrypto.decrypt(readData, password: syncPassword)
            log.append(plain == sample ? "✓ Gelesen und entschlüsselt, Inhalt stimmt" : "✗ Inhalt weicht ab")

            coordinator.coordinate(writingItemAt: file, options: .forDeleting, error: &err) { url in
                try? FileManager.default.removeItem(at: url)
            }
            log.append(err == nil ? "✓ Testdatei gelöscht" : "! Löschen: \(err!.localizedDescription)")
            log.append("Hinweis: Ob die Datei wirklich im ByCS-Drive ankommt, im Browser unter ByCS-Drive prüfen (vor dem Löschen kurz pausieren lässt sich mit „Nur schreiben“).")
        } catch {
            log.append("✗ \(error.localizedDescription)")
        }
        return log
    }

    /// Schreibt nur und lässt die Datei liegen, damit man sie im ByCS-Drive im Browser sehen kann.
    static func writeOnly(folder: URL, syncPassword: String) -> String {
        let ok = folder.startAccessingSecurityScopedResource()
        defer { if ok { folder.stopAccessingSecurityScopedResource() } }
        let file = folder.appendingPathComponent("sync-test.sync")
        do {
            try SyncCrypto.encrypt(SyncTest.sampleJSON(), password: syncPassword).write(to: file, options: .atomic)
            return "✓ sync-test.sync geschrieben. Jetzt im ByCS-Drive im Browser nachsehen, danach dort löschen."
        } catch {
            return "✗ \(error.localizedDescription)"
        }
    }
}
