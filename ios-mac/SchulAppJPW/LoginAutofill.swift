import Foundation
import WebKit

/// Merkt sich Anmeldedaten (nach Rückfrage) und füllt sie beim nächsten Mal automatisch aus.
/// Das Skript läuft in einer eigenen „Welt“: Die Webseite selbst kann die gespeicherten Daten nicht abfragen.
@MainActor
final class LoginAutofill: NSObject, WKScriptMessageHandlerWithReply {
    static let shared = LoginAutofill()
    static let handlerName = "schulappLogin"
    static let world = WKContentWorld.defaultClient

    /// Benutzername aus einem ersten Anmeldeschritt (Seite nur mit Benutzerfeld), je Host.
    private var pendingUser: [String: String] = [:]
    /// Schon gefragt in dieser Sitzung (nicht jedes Mal erneut nachfragen).
    private var askedThisSession: Set<String> = []

    static let script = #"""
    (function(){
      if (location.protocol !== 'https:' || window.__schulappLogin) return;
      window.__schulappLogin = true;
      var H = window.webkit && webkit.messageHandlers && webkit.messageHandlers.schulappLogin;
      if (!H) return;
      function vis(el){ return !!(el.offsetWidth || el.offsetHeight || el.getClientRects().length); }
      function all(sel, scope){ return Array.prototype.filter.call((scope || document).querySelectorAll(sel), vis); }
      function pw(){ return all('input[type=password]')[0] || null; }
      var EXPLICIT = 'input[autocomplete=username],input[autocomplete=email],input[type=email],input[name*=user i],input[id*=user i],input[name*=login i],input[id*=login i],input[name*=mail i],input[id*=mail i],input[name=j_username]';
      function user(p){
        var scope = (p && p.form) || document;
        var list = all(EXPLICIT, scope);
        if (!list.length && p) list = all('input[type=text]', scope);
        return list.filter(function(el){ return !/search|suche|^q$/i.test((el.name||'') + ' ' + (el.id||'')); })[0] || null;
      }
      function setVal(el, v){
        if (!el || !v || el.value) return;
        var d = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value');
        d.set.call(el, v);
        el.dispatchEvent(new Event('input', {bubbles: true}));
        el.dispatchEvent(new Event('change', {bubbles: true}));
      }
      var filled = false;
      function fill(){
        if (filled) return;
        var p = pw(), u = user(p);
        if (!p && !u) return;
        filled = true;
        H.postMessage({t: 'get'}).then(function(c){
          if (!c) return;
          if (u && c.user) setVal(u, c.user);
          if (p && c.pass) setVal(p, c.pass);
        }).catch(function(){});
      }
      var sent = '';
      function grab(){
        var p = pw(), u = user(p);
        var uv = u ? u.value.trim() : '', pv = p ? p.value : '';
        if (!uv && !pv) return;
        var key = uv + '\n' + pv;
        if (key === sent) return;
        sent = key;
        H.postMessage({t: 'save', user: uv, pass: pv}).catch(function(){});
      }
      document.addEventListener('submit', grab, true);
      document.addEventListener('click', function(e){
        var b = e.target.closest && e.target.closest('button,input[type=submit],[role=button]');
        if (b) grab();
      }, true);
      document.addEventListener('keydown', function(e){
        if (e.key === 'Enter' && e.target && e.target.tagName === 'INPUT') grab();
      }, true);
      var tries = 0;
      var iv = setInterval(function(){ fill(); if (filled || ++tries > 30) clearInterval(iv); }, 500);
      fill();
    })();
    """#

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        let origin = message.frameInfo.securityOrigin
        guard origin.protocol == "https", !origin.host.isEmpty,
              let body = message.body as? [String: Any], let type = body["t"] as? String else {
            replyHandler(nil, nil)
            return
        }
        let host = origin.host.lowercased()
        switch type {
        case "get":
            if let c = CredentialStore.load(host: host) {
                replyHandler(["user": c.user, "pass": c.password], nil)
            } else {
                replyHandler(nil, nil)
            }
        case "save":
            replyHandler(nil, nil)
            let user = (body["user"] as? String) ?? ""
            let pass = (body["pass"] as? String) ?? ""
            if pass.isEmpty {
                if !user.isEmpty { pendingUser[host] = user }
                return
            }
            let name = user.isEmpty ? (pendingUser[host] ?? "") : user
            offerToSave(CredentialStore.Credential(user: name, password: pass), host: host, in: message.webView)
        default:
            replyHandler(nil, nil)
        }
    }

    private func offerToSave(_ credential: CredentialStore.Credential, host: String, in webView: WKWebView?) {
        if CredentialStore.isNever(host) { return }
        if let old = CredentialStore.load(host: host), old.user == credential.user, old.password == credential.password { return }
        guard let webView, !askedThisSession.contains(host) else { return }
        askedThisSession.insert(host)
        WebDialogs.choose(
            "Anmeldedaten für \(host) merken?",
            info: "Sie werden verschlüsselt im Schlüsselbund dieses Geräts gespeichert und beim nächsten Mal automatisch eingetragen.",
            buttons: ["Merken", "Nicht jetzt", "Nie für diese Seite"],
            in: webView
        ) { choice in
            switch choice {
            case 0: CredentialStore.save(credential, host: host)
            case 2: CredentialStore.setNever(host)
            default: break
            }
        }
    }
}
