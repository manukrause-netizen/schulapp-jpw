import Foundation
import WebKit
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Öffnet Links außerhalb der App.
@MainActor
enum Platform {
    /// Öffnet eine Adresse mit der zuständigen App (z. B. Mail für mailto:).
    static func openExternally(_ url: URL) {
        #if os(iOS)
        UIApplication.shared.open(url)
        #else
        NSWorkspace.shared.open(url)
        #endif
    }

    /// Öffnet eine Internetseite in Safari (ByCS-Drive, pdf.html).
    static func openInSafari(_ url: URL) {
        #if os(iOS)
        // iPadOS 17+: „x-safari-https://…“ öffnet Safari, auch wenn ein anderer Standardbrowser eingestellt ist.
        if let forced = URL(string: "x-safari-" + url.absoluteString) {
            UIApplication.shared.open(forced, options: [:]) { ok in
                if !ok { UIApplication.shared.open(url) }
            }
        } else {
            UIApplication.shared.open(url)
        }
        #else
        let workspace = NSWorkspace.shared
        if let safari = workspace.urlForApplication(withBundleIdentifier: "com.apple.Safari") {
            workspace.open([url], withApplicationAt: safari, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                if error != nil {
                    DispatchQueue.main.async { NSWorkspace.shared.open(url) }
                }
            }
        } else {
            workspace.open(url)
        }
        #endif
    }
}

#if os(iOS)
extension UIView {
    /// Der oberste angezeigte View-Controller – zum Anzeigen von Hinweisen und dem Teilen-Blatt.
    var topViewController: UIViewController? {
        var controller = window?.rootViewController
        while let presented = controller?.presentedViewController, !presented.isBeingDismissed {
            controller = presented
        }
        return controller
    }
}
#endif
