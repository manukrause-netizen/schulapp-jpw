import Foundation

/// Ablage für erzeugte PDFs (Zeugnisse, LEG, Notenberichte, Notenlisten, Lehrnachweise) und Mail-Anhänge.
/// Die Dateien sind unverschlüsselt, deshalb:
/// - eigener Ordner mit Dateischutz „Complete“ (iPad: nur lesbar, solange das Gerät entsperrt ist;
///   neue Dateien im Ordner übernehmen diesen Schutz),
/// - wird beim Start der App und beim Sperren geleert.
/// Was weitergegeben werden soll, sichert man über „Teilen“ bzw. „Sichern“ an einem bewussten Ort.
enum ExportOrdner {
    static var ordner: URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Exporte", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        #if os(iOS)
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: dir.path)
        #endif
        return dir
    }

    /// Pfad für eine neue Exportdatei („/“ im Namen wird ersetzt).
    static func datei(_ name: String) -> URL {
        let url = ordner.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-"))
        try? FileManager.default.removeItem(at: url)
        return url
    }

    /// Löscht alle Exporte. Auch alte Dateien aus früheren Versionen direkt im temporären Ordner.
    static func aufraeumen() {
        let fm = FileManager.default
        try? fm.removeItem(at: fm.temporaryDirectory.appendingPathComponent("Exporte", isDirectory: true))
        try? fm.removeItem(at: fm.temporaryDirectory.appendingPathComponent("Dienstmail", isDirectory: true))
        if let alte = try? fm.contentsOfDirectory(at: fm.temporaryDirectory, includingPropertiesForKeys: nil) {
            for d in alte where ["pdf", "csv"].contains(d.pathExtension.lowercased()) && !d.lastPathComponent.hasPrefix("pdfwandler-") { try? fm.removeItem(at: d) }
        }
    }
}
