import Foundation
import WebKit
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Exporte der Web-App (PDF, CSV, Sicherungen) kommen als Download an.
/// iPad/iPhone: Teilen-Blatt („In Dateien sichern“, AirDrop …). Mac: „Sichern“-Dialog.
@MainActor
final class DownloadHandler: NSObject, WKDownloadDelegate {
    weak var webView: WKWebView?
    private var files: [ObjectIdentifier: URL] = [:]

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("Downloads-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            completionHandler(nil)
            return
        }
        let name = suggestedFilename.isEmpty ? "Download" : suggestedFilename
        let target = folder.appendingPathComponent(name)
        files[ObjectIdentifier(download)] = target
        completionHandler(target)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let file = files.removeValue(forKey: ObjectIdentifier(download)) else { return }
        export(file)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        files.removeValue(forKey: ObjectIdentifier(download))
        guard let webView else { return }
        WebDialogs.alert("Die Datei konnte nicht gespeichert werden: \(error.localizedDescription)", in: webView) {}
    }

    private func export(_ file: URL) {
        guard let webView else { return }
        #if os(iOS)
        guard let vc = webView.topViewController else { return }
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = webView
            popover.sourceRect = CGRect(x: webView.bounds.midX, y: webView.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        vc.present(sheet, animated: true)
        #else
        let panel = NSSavePanel()
        panel.nameFieldStringValue = file.lastPathComponent
        panel.canCreateDirectories = true
        let save: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let destination = panel.url else { return }
            do {
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.copyItem(at: file, to: destination)
            } catch {
                NSAlert(error: error).runModal()
            }
        }
        if let window = webView.window {
            panel.beginSheetModal(for: window, completionHandler: save)
        } else {
            save(panel.runModal())
        }
        #endif
    }
}
