import Foundation
import WebKit

/// Liest ungelesene Nachrichten aus Seiten, die die Zahl nicht in den Titel schreiben
/// (z. B. Outlook im Web: Zahl steht beim Ordner „Posteingang“).
@MainActor
final class UnreadWatcher: NSObject, WKScriptMessageHandler {
    static let shared = UnreadWatcher()
    static let handlerName = "schulappUnread"

    /// Läuft nur auf Mail-Seiten und meldet die Zahl beim Posteingang alle paar Sekunden, wenn sie sich ändert.
    static let script = #"""
    (function(){
      if (window.top !== window) return;
      if (!/outlook|owa|mail\.schule\.bayern\.de/i.test(location.hostname)) return;
      var last = -2;
      function count(){
        var items = document.querySelectorAll('[role="treeitem"],[role="option"],[data-folder-name]');
        for (var i = 0; i < items.length; i++) {
          var el = items[i];
          var t = ((el.getAttribute('aria-label') || el.getAttribute('title') || '') + ' ' + (el.textContent || '')).replace(/\s+/g, ' ').trim();
          if (!/^(Posteingang|Inbox)\b/i.test(t)) continue;
          var m = t.match(/^(?:Posteingang|Inbox)\D*?(\d{1,5})/i);
          return m ? parseInt(m[1], 10) : 0;
        }
        return null;
      }
      function tick(){
        var c = count();
        if (c === null || c === last) return;
        last = c;
        try { window.webkit.messageHandlers.schulappUnread.postMessage(c); } catch (e) {}
      }
      setTimeout(tick, 1500);
      setInterval(tick, 4000);
    })();
    """#

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.handlerName else { return }
        let value = (message.body as? NSNumber)?.intValue
        let webView = message.webView
        AppModel.shared.tabs.first(where: { $0.webView === webView })?.setPageUnread(value)
    }
}
