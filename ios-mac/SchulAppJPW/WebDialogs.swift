import Foundation
import WebKit
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// alert(), confirm() und prompt() der Web-App als native Dialoge –
/// WKWebView zeigt diese sonst gar nicht an.
@MainActor
enum WebDialogs {
    static func alert(_ message: String, in webView: WKWebView, done: @escaping () -> Void) {
        #if os(iOS)
        guard let vc = webView.topViewController else { done(); return }
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in done() })
        vc.present(a, animated: true)
        #else
        let a = NSAlert()
        a.messageText = message
        a.addButton(withTitle: "OK")
        if let window = webView.window {
            a.beginSheetModal(for: window) { _ in done() }
        } else {
            a.runModal()
            done()
        }
        #endif
    }

    static func confirm(_ message: String, in webView: WKWebView, done: @escaping (Bool) -> Void) {
        #if os(iOS)
        guard let vc = webView.topViewController else { done(false); return }
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in done(false) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in done(true) })
        vc.present(a, animated: true)
        #else
        let a = NSAlert()
        a.messageText = message
        a.addButton(withTitle: "OK")
        a.addButton(withTitle: "Abbrechen")
        if let window = webView.window {
            a.beginSheetModal(for: window) { done($0 == .alertFirstButtonReturn) }
        } else {
            done(a.runModal() == .alertFirstButtonReturn)
        }
        #endif
    }

    static func prompt(_ message: String, defaultText: String?, in webView: WKWebView, done: @escaping (String?) -> Void) {
        #if os(iOS)
        guard let vc = webView.topViewController else { done(nil); return }
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addTextField { $0.text = defaultText }
        a.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in done(nil) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { [weak a] _ in done(a?.textFields?.first?.text ?? "") })
        vc.present(a, animated: true)
        #else
        let a = NSAlert()
        a.messageText = message
        a.addButton(withTitle: "OK")
        a.addButton(withTitle: "Abbrechen")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        field.stringValue = defaultText ?? ""
        a.accessoryView = field
        if let window = webView.window {
            a.beginSheetModal(for: window) { done($0 == .alertFirstButtonReturn ? field.stringValue : nil) }
        } else {
            done(a.runModal() == .alertFirstButtonReturn ? field.stringValue : nil)
        }
        #endif
    }

    /// Auswahl mit mehreren Knöpfen. done bekommt die Nummer des gewählten Knopfes (0 = erster).
    static func choose(_ title: String, info: String, buttons: [String], in webView: WKWebView,
                       done: @escaping (Int) -> Void) {
        #if os(iOS)
        guard let vc = webView.topViewController else { done(buttons.count - 1); return }
        let a = UIAlertController(title: title, message: info, preferredStyle: .alert)
        for (index, label) in buttons.enumerated() {
            a.addAction(UIAlertAction(title: label, style: index == 1 ? .cancel : (index == 2 ? .destructive : .default)) { _ in done(index) })
        }
        vc.present(a, animated: true)
        #else
        let a = NSAlert()
        a.messageText = title
        a.informativeText = info
        buttons.forEach { a.addButton(withTitle: $0) }
        let map: (NSApplication.ModalResponse) -> Int = { $0.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue }
        if let window = webView.window {
            a.beginSheetModal(for: window) { done(map($0)) }
        } else {
            done(map(a.runModal()))
        }
        #endif
    }

    #if os(macOS)
    /// Dateiauswahl für <input type="file"> (Logo, Sicherung einspielen, Bilder im Whiteboard).
    static func openPanel(_ parameters: WKOpenPanelParameters, in webView: WKWebView, done: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.canChooseFiles = true
        if let window = webView.window {
            panel.beginSheetModal(for: window) { done($0 == .OK ? panel.urls : nil) }
        } else {
            done(panel.runModal() == .OK ? panel.urls : nil)
        }
    }
    #endif
}
