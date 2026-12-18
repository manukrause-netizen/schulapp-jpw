import SwiftUI
import WebKit

/// Dienstmail (Outlook im Web, mail.schule.bayern.de/owa) in der App.
/// Lädt beim Start im Hintergrund, damit der Zähler ungelesener Mails am Modulnamen
/// und die Heute-Kachel „Neue Mails“ stimmen. Die Anmeldung bleibt erhalten; auf Wunsch
/// merkt sich die App die Anmeldedaten im Schlüsselbund dieses Geräts.
/// Betreffzeilen und Absender bleiben nur im Arbeitsspeicher (nicht in der Sync-Datei).
@MainActor
final class MailBrowser: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate,
                         WKScriptMessageHandlerWithReply, WKDownloadDelegate {
    static let shared = MailBrowser()
    static let host = "mail.schule.bayern.de"
    static let start = URL(string: "https://mail.schule.bayern.de/owa/#path=/mail")!
    static let handler = "schulappMail"
    private static let schluesselBenutzer = "dienstmail.benutzer"
    private static let schluesselPasswort = "dienstmail.passwort"
    private static let nieMerken = "v2.mailNichtMerken"

    struct Mail: Identifiable, Equatable {
        let id: String
        let von: String
        let betreff: String
        let zeit: Date?
    }

    enum Zustand: Equatable { case unbekannt, anmelden, angemeldet }

    let webView: WKWebView
    @Published var kannZurueck = false
    @Published var kannVor = false
    @Published private(set) var zustand: Zustand = .unbekannt
    /// Ungelesene Mails im Posteingang (nil = noch unbekannt).
    @Published private(set) var ungelesen: Int?
    /// Die neuesten ungelesenen Mails (nur wenn Outlook sie liefert).
    @Published private(set) var neue: [Mail] = []
    @Published private(set) var letzterAbruf: Date?

    private var geladen = false
    private var abrufTask: Task<Void, Never>?
    private var gefragt = false
    /// Verhindert eine Schleife, wenn das gespeicherte Passwort nicht mehr stimmt.
    private var autoAnmeldungVersucht = false
    private var downloads: [WKDownload: URL] = [:]
    private var nachKlickTask: Task<Void, Never>?
    /// Sitzungs-Cookies der Dienstmail wurden nach dieser Anmeldung schon verlängert.
    private var anmeldungGehalten = false
    /// Nach einer Fehlerseite der Anmeldung einmal selbst neu anfangen (alte Cookies weg).
    private var neustartNachFehlerVersucht = false
    /// Einmalig: Anmelde-Cookies früherer Versionen entfernen (siehe `alteCookiesEntfernen`).
    private static let cookiesBereinigt = "v2.mailCookiesBereinigt1"

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = "Version/18.0 Safari/605.1.15"
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        let ucc = WKUserContentController()
        // Läuft in einer eigenen „Welt“: Die Seite selbst kann die gespeicherten Daten nicht abfragen.
        ucc.addUserScript(WKUserScript(source: Self.anmeldeSkript, injectionTime: .atDocumentEnd,
                                       forMainFrameOnly: true, in: .defaultClient))
        ucc.addUserScript(WKUserScript(source: Self.aktivSkript, injectionTime: .atDocumentEnd,
                                       forMainFrameOnly: true, in: .defaultClient))
        config.userContentController = ucc
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        ucc.addScriptMessageHandler(self, contentWorld: .defaultClient, name: Self.handler)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
    }

    /// Einmal laden und danach jede Minute die ungelesenen Mails abfragen.
    func ladeStart() {
        guard !geladen else { return }
        geladen = true
        if UserDefaults.standard.bool(forKey: Self.cookiesBereinigt) {
            webView.load(URLRequest(url: Self.start))
        } else {
            // Frühere Versionen haben auch die Cookies der Microsoft-Anmeldeseite (AD FS) auf 7 Tage
            // verlängert. Veraltete Anmelde-Cookies führen dort zu „Es ist ein Fehler aufgetreten“.
            alteCookiesEntfernen { [weak self] in
                UserDefaults.standard.set(true, forKey: Self.cookiesBereinigt)
                self?.webView.load(URLRequest(url: Self.start))
            }
        }
        abrufTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                await self?.abrufen()
            }
        }
    }

    func posteingang() { webView.load(URLRequest(url: Self.start)) }

    /// Anmeldung neu beginnen: alle Cookies der Dienstmail und der Anmeldeseite löschen und neu laden.
    /// Hilft, wenn die Anmeldeseite nur noch „Es ist ein Fehler aufgetreten“ zeigt.
    func anmeldungZuruecksetzen() {
        autoAnmeldungVersucht = false
        anmeldungGehalten = false
        let fehlerHost = webView.url?.host?.lowercased()
        alleCookiesEntfernen(auch: fehlerHost) { [weak self] in
            guard let self else { return }
            if self.geladen { self.webView.load(URLRequest(url: Self.start)) } else { self.ladeStart() }
        }
    }

    /// Dürfen gespeicherte Zugangsdaten auf dieser Seite eingetragen werden? Nur in Outlook selbst
    /// oder auf der Anmeldeseite (AD FS, Pfad /adfs/) unter schule.bayern.de, sonst nirgends.
    static func darfAnmelden(_ url: URL?) -> Bool {
        guard let url, url.scheme == "https", let h = url.host?.lowercased() else { return false }
        if h == Self.host { return true }
        return h.hasSuffix(".schule.bayern.de") && url.path.lowercased().hasPrefix("/adfs/")
    }

    /// Cookies der Anmeldeseite (AD FS: Namen beginnen mit „MSIS“) gehören der Anmeldeseite.
    /// Die App verlängert oder verändert sie nie, sonst passt der Anmeldevorgang nicht mehr zusammen.
    private static func istAnmeldeCookie(_ c: HTTPCookie) -> Bool {
        c.name.uppercased().hasPrefix("MSIS") || c.domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) != Self.host
    }

    private func alteCookiesEntfernen(fertig: @escaping () -> Void) {
        let store = webView.configuration.websiteDataStore.httpCookieStore
        store.getAllCookies { cookies in
            let weg = cookies.filter { c in
                let d = c.domain.lowercased()
                return d.hasSuffix("schule.bayern.de") && Self.istAnmeldeCookie(c)
            }
            Self.loeschen(weg, in: store, fertig: fertig)
        }
    }

    private func alleCookiesEntfernen(auch host: String?, fertig: @escaping () -> Void) {
        let store = webView.configuration.websiteDataStore.httpCookieStore
        store.getAllCookies { cookies in
            let weg = cookies.filter { c in
                let d = c.domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
                if d.hasSuffix("schule.bayern.de") { return true }
                if let host, !host.isEmpty { return host == d || host.hasSuffix("." + d) }
                return false
            }
            Self.loeschen(weg, in: store, fertig: fertig)
        }
    }

    private static func loeschen(_ cookies: [HTTPCookie], in store: WKHTTPCookieStore, fertig: @escaping () -> Void) {
        guard !cookies.isEmpty else { fertig(); return }
        let gruppe = DispatchGroup()
        for c in cookies {
            gruppe.enter()
            store.delete(c) { gruppe.leave() }
        }
        gruppe.notify(queue: .main, execute: fertig)
    }

    var gespeicherteAnmeldung: Bool { !Keychain.get(Self.schluesselBenutzer).isEmpty }

    var gespeicherterBenutzer: String {
        // Demo-Screenshots: keine echte Adresse aus dem Schlüsselbund zeigen.
        if UserDefaults.standard.bool(forKey: "demo") { return "lehrkraft@schule.example" }
        return Keychain.get(Self.schluesselBenutzer)
    }

    /// Anmeldung in den Einstellungen hinterlegen (Schlüsselbund dieses Geräts) und gleich anmelden.
    func anmeldungSpeichern(benutzer: String, passwort: String) {
        _ = Keychain.set(benutzer, for: Self.schluesselBenutzer)
        _ = Keychain.set(passwort, for: Self.schluesselPasswort)
        UserDefaults.standard.removeObject(forKey: Self.nieMerken)
        objectWillChange.send()
        // Mit den neuen Daten frisch anmelden: alte Sitzung und Anmelde-Cookies verwerfen.
        neustartNachFehlerVersucht = false
        anmeldungZuruecksetzen()
    }

    func anmeldungVergessen() {
        Keychain.entfernen(Self.schluesselBenutzer)
        Keychain.entfernen(Self.schluesselPasswort)
        UserDefaults.standard.removeObject(forKey: Self.nieMerken)
        objectWillChange.send()
    }

    // MARK: Ungelesene Mails

    /// Fragt Outlook nach dem Posteingang. Gelingt das nicht, wird die Zahl aus der Seite gelesen.
    func abrufen() async {
        guard let url = webView.url, url.host?.lowercased() == Self.host else { return }
        if url.path.lowercased().contains("/owa/auth") { setzeAbgemeldet(); return }
        guard let r = try? await webView.callAsyncJavaScript(Self.abrufSkript, arguments: [:], in: nil,
                                                              contentWorld: .defaultClient) as? [String: Any],
              let status = r["status"] as? String else { return }
        switch status {
        case "ok":
            zustand = .angemeldet
            autoAnmeldungVersucht = false
            neustartNachFehlerVersucht = false
            anmeldungHalten()
            if let n = (r["ungelesen"] as? NSNumber)?.intValue { ungelesen = n }
            let liste = (r["mails"] as? [[String: Any]]) ?? []
            let iso = ISO8601DateFormatter()
            let isoBruch = ISO8601DateFormatter()
            isoBruch.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            neue = liste.map { m in
                Mail(id: m["id"] as? String ?? UUID().uuidString,
                     von: m["von"] as? String ?? "",
                     betreff: (m["betreff"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "(kein Betreff)",
                     zeit: (m["zeit"] as? String).flatMap { iso.date(from: $0) ?? isoBruch.date(from: $0) })
            }
            letzterAbruf = Date()
        case "seite":
            // Nur die Zahl aus der Ordnerliste (ältere Outlook-Version oder Schnittstelle gesperrt).
            zustand = .angemeldet
            if let n = (r["ungelesen"] as? NSNumber)?.intValue { ungelesen = n }
            neue = []
            letzterAbruf = Date()
        case "login":
            setzeAbgemeldet()
        default:
            break
        }
        dockZahl()
    }

    private func setzeAbgemeldet() {
        anmeldungGehalten = false
        zustand = .anmelden
        ungelesen = nil
        neue = []
        dockZahl()
    }

    private func dockZahl() {
        #if os(macOS)
        NSApp.dockTile.badgeLabel = (ungelesen ?? 0) > 0 ? String(ungelesen!) : nil
        #endif
    }

    /// Sitzungs-Cookies der Dienstmail verfallen sonst beim Beenden der App: 7 Tage aufheben.
    /// Nur einmal je Anmeldung, erst wenn Outlook sicher angemeldet ist, und nur die Cookies von
    /// Outlook selbst. Die Cookies der Anmeldeseite (AD FS) bleiben unberührt: Werden sie während
    /// des Anmeldens überschrieben, meldet die Anmeldeseite „Es ist ein Fehler aufgetreten“.
    private func anmeldungHalten() {
        guard !anmeldungGehalten else { return }
        anmeldungGehalten = true
        let store = webView.configuration.websiteDataStore.httpCookieStore
        store.getAllCookies { cookies in
            for c in cookies where c.isSessionOnly && !Self.istAnmeldeCookie(c) {
                var p = c.properties ?? [:]
                p[.expires] = Date().addingTimeInterval(7 * 24 * 3600)
                p.removeValue(forKey: .discard)
                p.removeValue(forKey: .maximumAge)
                if let neu = HTTPCookie(properties: p) { store.setCookie(neu) }
            }
        }
    }

    private func aktualisieren() {
        kannZurueck = webView.canGoBack
        kannVor = webView.canGoForward
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { aktualisieren() }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { aktualisieren() }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { aktualisieren() }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        aktualisieren()
        Task { [weak self] in await self?.fehlerseitePruefen() }
        guard webView.url?.host?.lowercased() == Self.host else { return }
        let pfad = webView.url?.path.lowercased() ?? ""
        if pfad.contains("/owa/auth") || pfad.hasPrefix("/adfs") {
            setzeAbgemeldet()
        } else {
            // Outlook braucht nach dem Laden einen Moment, bis die Ordnerliste steht.
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                await self?.abrufen()
            }
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.shouldPerformDownload { decisionHandler(.download); return }
        // Links in Mails auf fremde Seiten im Browser öffnen, damit die Dienstmail offen bleibt.
        if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url,
           let h = url.host?.lowercased(), !h.hasSuffix("schule.bayern.de") {
            Self.extern(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let anhang = (navigationResponse.response as? HTTPURLResponse)?
            .value(forHTTPHeaderField: "Content-Disposition")?.lowercased().hasPrefix("attachment") ?? false
        decisionHandler(anhang || !navigationResponse.canShowMIMEType ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    // MARK: WKDownloadDelegate (Anhänge)

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let ordner = ExportOrdner.ordner.appendingPathComponent("Dienstmail", isDirectory: true)
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        let ziel = ordner.appendingPathComponent(suggestedFilename.isEmpty ? "Anhang" : suggestedFilename)
        try? FileManager.default.removeItem(at: ziel)
        downloads[download] = ziel
        completionHandler(ziel)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let datei = downloads.removeValue(forKey: download) else { return }
        Self.anhangWeitergeben(datei)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloads.removeValue(forKey: download)
        Hinweis.zeige("Der Anhang konnte nicht geladen werden.", abbrechen: false) { _ in }
    }

    // MARK: WKUIDelegate

    /// Neue Fenster: Outlook-Seiten im selben Fenster, fremde Seiten im Browser.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            if let h = url.host?.lowercased(), h.hasSuffix("schule.bayern.de") {
                webView.load(URLRequest(url: url))
            } else if url.scheme == "http" || url.scheme == "https" || url.scheme == "mailto" {
                Self.extern(url)
            }
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        Hinweis.zeige(message, abbrechen: false) { _ in completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        Hinweis.zeige(message, abbrechen: true, fertig: completionHandler)
    }

    // MARK: Anmeldedaten (Schlüsselbund)

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        let origin = message.frameInfo.securityOrigin
        guard origin.protocol == "https", message.frameInfo.isMainFrame,
              Self.darfAnmelden(message.frameInfo.request.url),
              message.frameInfo.request.url?.host?.lowercased() == origin.host.lowercased(),
              let body = message.body as? [String: Any], let typ = body["t"] as? String else {
            replyHandler(nil, nil); return
        }
        switch typ {
        case "benutzer":
            // Erste Seite einer zweistufigen Anmeldung (nur Benutzername): eintragen, noch nicht senden.
            let u = Keychain.get(Self.schluesselBenutzer)
            replyHandler(u.isEmpty ? nil : ["user": u, "submit": !autoAnmeldungVersucht], nil)
        case "get":
            let u = Keychain.get(Self.schluesselBenutzer), p = Keychain.get(Self.schluesselPasswort)
            guard !u.isEmpty, !p.isEmpty else { replyHandler(nil, nil); return }
            // Nur einmal automatisch abschicken, falls das Passwort inzwischen geändert wurde.
            let senden = !autoAnmeldungVersucht
            autoAnmeldungVersucht = true
            replyHandler(["user": u, "pass": p, "submit": senden], nil)
        case "aktiv":
            replyHandler(nil, nil)
            nachKlick()
        case "save":
            replyHandler(nil, nil)
            let u = (body["user"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            let p = body["pass"] as? String ?? ""
            merkenAnbieten(benutzer: u, passwort: p)
        default:
            replyHandler(nil, nil)
        }
    }

    private func merkenAnbieten(benutzer: String, passwort: String) {
        guard !benutzer.isEmpty, !passwort.isEmpty else { return }
        if Keychain.get(Self.schluesselBenutzer) == benutzer, Keychain.get(Self.schluesselPasswort) == passwort { return }
        if gespeicherteAnmeldung {
            // Passwort wurde geändert: still aktualisieren.
            Keychain.set(benutzer, for: Self.schluesselBenutzer)
            Keychain.set(passwort, for: Self.schluesselPasswort)
            return
        }
        guard !gefragt, !UserDefaults.standard.bool(forKey: Self.nieMerken) else { return }
        gefragt = true
        Hinweis.zeige("Anmeldedaten der Dienstmail auf diesem Gerät merken?\n\nSie werden verschlüsselt im Schlüsselbund gespeichert (nicht in der Sync-Datei). Die App meldet sich dann selbst wieder an, damit der Zähler neuer Mails stimmt.",
                      abbrechen: true) { ja in
            if ja {
                Keychain.set(benutzer, for: Self.schluesselBenutzer)
                Keychain.set(passwort, for: Self.schluesselPasswort)
            } else {
                UserDefaults.standard.set(true, forKey: Self.nieMerken)
            }
            self.objectWillChange.send()
        }
    }

    /// Mail aus der Heute-Kachel öffnen: sofort als gelesen markieren (Zähler sinkt gleich)
    /// und die Mail selbst in der Dienstmail anzeigen statt nur den Posteingang.
    func oeffne(_ m: Mail) {
        neue.removeAll { $0.id == m.id }
        if let n = ungelesen, n > 0 { ungelesen = n - 1 }
        dockZahl()
        guard !m.id.isEmpty else { return }
        var c = URLComponents(url: Self.start, resolvingAgainstBaseURL: false)
        c?.path = "/owa/"
        c?.fragment = nil
        c?.queryItems = [URLQueryItem(name: "ItemID", value: m.id),
                         URLQueryItem(name: "exvsurl", value: "1"),
                         URLQueryItem(name: "viewmodel", value: "ReadMessageItem")]
        Task { [weak self] in
            guard let self else { return }
            _ = try? await webView.callAsyncJavaScript(Self.gelesenSkript, arguments: ["id": m.id], in: nil,
                                                        contentWorld: .defaultClient)
            if let url = c?.url { webView.load(URLRequest(url: url)) }
            nachKlick()
        }
    }

    /// Nach einem Klick in der Dienstmail (z. B. Mail geöffnet) den Zähler gleich neu holen.
    /// Outlook markiert die Mail erst kurz danach als gelesen, daher mehrmals kurz hintereinander.
    private func nachKlick() {
        nachKlickTask?.cancel()
        nachKlickTask = Task { [weak self] in
            for warten in [700, 1500, 3000, 5000] as [UInt64] {
                try? await Task.sleep(nanoseconds: warten * 1_000_000)
                if Task.isCancelled { return }
                await self?.abrufen()
            }
        }
    }

    /// Zeigt die Anmeldeseite (AD FS) ihre Fehlerseite, einmal mit frischen Cookies neu anfangen.
    /// Klappt es dann immer noch nicht, bleibt die Seite stehen (Knopf „Anmeldung zurücksetzen“).
    private func fehlerseitePruefen() async {
        guard let url = webView.url, url.scheme == "https" else { return }
        guard let fehler = try? await webView.evaluateJavaScript(Self.fehlerSkript) as? Bool, fehler else { return }
        setzeAbgemeldet()
        guard !neustartNachFehlerVersucht else { return }
        neustartNachFehlerVersucht = true
        anmeldungZuruecksetzen()
    }

    // MARK: Hilfen

    static func extern(_ url: URL) {
        #if os(macOS)
        NSWorkspace.shared.open(url)
        #else
        UIApplication.shared.open(url)
        #endif
    }

    static func anhangWeitergeben(_ datei: URL) {
        #if os(macOS)
        let panel = NSSavePanel()
        panel.nameFieldStringValue = datei.lastPathComponent
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if panel.runModal() == .OK, let ziel = panel.url {
            try? FileManager.default.removeItem(at: ziel)
            try? FileManager.default.copyItem(at: datei, to: ziel)
        }
        #else
        let vc = UIActivityViewController(activityItems: [datei], applicationActivities: nil)
        let szene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var oben = szene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let p = oben?.presentedViewController { oben = p }
        if let pop = vc.popoverPresentationController, let v = oben?.view {
            pop.sourceView = v
            pop.sourceRect = CGRect(x: v.bounds.midX, y: v.bounds.midY, width: 1, height: 1)
            pop.permittedArrowDirections = []
        }
        oben?.present(vc, animated: true)
        #endif
    }

    /// Fragt Outlook (Exchange) im Namen der angemeldeten Seite: Ungelesen-Zahl des Posteingangs
    /// und die neuesten ungelesenen Mails. Klappt das nicht, Zahl aus der Ordnerliste lesen.
    static let abrufSkript = #"""
    function ausSeite() {
      var t = document.title || '';
      var m = t.match(/\((\d{1,5})\)/);
      if (m) return parseInt(m[1], 10);
      var items = document.querySelectorAll('[role="treeitem"],[role="option"],[data-folder-name]');
      for (var i = 0; i < items.length; i++) {
        var el = items[i];
        var s = ((el.getAttribute('aria-label') || el.getAttribute('title') || '') + ' ' + (el.textContent || '')).replace(/\s+/g, ' ').trim();
        if (!/^(Posteingang|Inbox)\b/i.test(s)) continue;
        var z = s.match(/^(?:Posteingang|Inbox)\D*?(\d{1,5})/i);
        return z ? parseInt(z[1], 10) : 0;
      }
      return null;
    }
    if (/\/owa\/auth/i.test(location.pathname) || document.querySelector('input[type=password]')) return {status: 'login'};
    var canary = (document.cookie.match(/(?:^|;\s*)X-OWA-CANARY=([^;]+)/i) || [])[1] || '';
    async function rufe(aktion, body) {
      var r = await fetch('/owa/service.svc?action=' + aktion + '&app=Mail', {
        method: 'POST', credentials: 'same-origin',
        headers: {'Action': aktion, 'Content-Type': 'application/json; charset=utf-8',
                  'X-OWA-CANARY': canary, 'X-Requested-With': 'XMLHttpRequest'},
        body: JSON.stringify(body)
      });
      if (r.status === 440 || r.status === 401) throw 'login';
      if (!r.ok) throw 'http';
      return r.json();
    }
    var kopf = {__type: 'JsonRequestHeaders:#Exchange', RequestServerVersion: 'Exchange2013'};
    var inbox = [{__type: 'DistinguishedFolderId:#Exchange', Id: 'inbox'}];
    function feld(f) { return {__type: 'PropertyUri:#Exchange', FieldURI: f}; }
    try {
      var g = await rufe('GetFolder', {__type: 'GetFolderJsonRequest:#Exchange', Header: kopf,
        Body: {__type: 'GetFolderRequest:#Exchange',
               FolderShape: {__type: 'FolderResponseShape:#Exchange', BaseShape: 'Default'}, FolderIds: inbox}});
      var ordner = g.Body.ResponseMessages.Items[0].Folders[0];
      var anzahl = ordner.UnreadCount || 0;
      var mails = [];
      if (anzahl > 0) {
        var sortierungen = ['DateTimeReceived', 'item:DateTimeReceived', null];
        var items = null;
        for (var k = 0; k < sortierungen.length && items === null; k++) {
          try {
            var body = {__type: 'FindItemRequest:#Exchange',
                   ItemShape: {__type: 'ItemResponseShape:#Exchange', BaseShape: 'Default'},
                   ParentFolderIds: inbox, Traversal: 'Shallow',
                   Paging: {__type: 'IndexedPageView:#Exchange', BasePoint: 'Beginning', Offset: 0, MaxEntriesReturned: 40}};
            if (sortierungen[k]) body.SortOrder = [{__type: 'SortResults:#Exchange', Order: 'Descending', Path: feld(sortierungen[k])}];
            var f = await rufe('FindItem', {__type: 'FindItemJsonRequest:#Exchange', Header: kopf, Body: body});
            var rm = f.Body.ResponseMessages.Items[0];
            if (rm.ResponseClass && rm.ResponseClass !== 'Success') continue;
            items = rm.RootFolder.Items || [];
          } catch (e) { if (e === 'login') throw e; }
        }
        (items || []).filter(function (x) { return x.IsRead === false; })
          .sort(function (a, b) { return String(b.DateTimeReceived || '').localeCompare(String(a.DateTimeReceived || '')); })
          .slice(0, 15).forEach(function (x) {
            var von = x.From && x.From.Mailbox ? (x.From.Mailbox.Name || x.From.Mailbox.EmailAddress || '') : '';
            mails.push({id: x.ItemId ? x.ItemId.Id : '', von: von, betreff: x.Subject || '', zeit: x.DateTimeReceived || ''});
          });
      }
      return {status: 'ok', ungelesen: anzahl, mails: mails};
    } catch (e) {
      if (e === 'login') return {status: 'login'};
      var n = ausSeite();
      return n === null ? {status: 'unbekannt'} : {status: 'seite', ungelesen: n};
    }
    """#

    /// Markiert eine Mail über Outlook (Exchange) als gelesen. `id` kommt als Argument.
    static let gelesenSkript = #"""
    if (location.hostname.toLowerCase() !== 'mail.schule.bayern.de') return false;
    var canary = (document.cookie.match(/(?:^|;\s*)X-OWA-CANARY=([^;]+)/i) || [])[1] || '';
    var kopf = {__type: 'JsonRequestHeaders:#Exchange', RequestServerVersion: 'Exchange2013'};
    var felder = ['IsRead', 'message:IsRead'];
    for (var i = 0; i < felder.length; i++) {
      try {
        var r = await fetch('/owa/service.svc?action=UpdateItem&app=Mail', {
          method: 'POST', credentials: 'same-origin',
          headers: {'Action': 'UpdateItem', 'Content-Type': 'application/json; charset=utf-8',
                    'X-OWA-CANARY': canary, 'X-Requested-With': 'XMLHttpRequest'},
          body: JSON.stringify({__type: 'UpdateItemJsonRequest:#Exchange', Header: kopf,
            Body: {__type: 'UpdateItemRequest:#Exchange', ConflictResolution: 'AlwaysOverwrite',
                   MessageDisposition: 'SaveOnly', SuppressReadReceipts: true,
                   ItemChanges: [{__type: 'ItemChange:#Exchange',
                     ItemId: {__type: 'ItemId:#Exchange', Id: id},
                     Updates: [{__type: 'SetItemField:#Exchange',
                       Path: {__type: 'PropertyUri:#Exchange', FieldURI: felder[i]},
                       Item: {__type: 'Message:#Exchange', IsRead: true}}]}]}})
        });
        if (!r.ok) continue;
        var j = await r.json();
        var rm = j.Body.ResponseMessages.Items[0];
        if (!rm.ResponseClass || rm.ResponseClass === 'Success') return true;
      } catch (e) {}
    }
    return false;
    """#

    /// Erkennt die Fehlerseite der Anmeldung (AD FS): „Es ist ein Fehler aufgetreten …“ mit „Fehlerdetails“.
    static let fehlerSkript = #"""
    (function () {
      if (document.querySelector('input[type=password]')) return false;
      var t = (document.body && document.body.innerText) || '';
      var adfs = !!document.getElementById('errorDetailsLink') || !!document.getElementById('openingMessage') || /\/adfs\//i.test(location.pathname);
      return adfs && /Es ist ein Fehler aufgetreten|An error occurred/i.test(t);
    })();
    """#

    /// Meldet Klicks und Tasten in Outlook, damit der Zähler sofort nachzieht.
    static let aktivSkript = #"""
    (function () {
      if (location.hostname.toLowerCase() !== 'mail.schule.bayern.de' || window.__schulappAktiv) return;
      window.__schulappAktiv = true;
      var H = window.webkit && webkit.messageHandlers && webkit.messageHandlers.schulappMail;
      if (!H) return;
      var zuletzt = 0;
      function melden() {
        var jetzt = Date.now();
        if (jetzt - zuletzt < 400) return;
        zuletzt = jetzt;
        H.postMessage({t: 'aktiv'}).catch(function () {});
      }
      document.addEventListener('click', melden, true);
      document.addEventListener('keyup', function (e) {
        if (/^(Arrow|Enter|Delete|Backspace| )/.test(e.key) || e.key === 'q') melden();
      }, true);
    })();
    """#

    /// Trägt gespeicherte Anmeldedaten auf der Outlook-Anmeldeseite ein und bietet nach dem
    /// Anmelden an, sie zu merken.
    static let anmeldeSkript = #"""
    (function () {
      var h = location.hostname.toLowerCase();
      var adfs = /\.schule\.bayern\.de$/.test(h) && /^\/adfs\//i.test(location.pathname);
      if ((h !== 'mail.schule.bayern.de' && !adfs) || window.__schulappMail) return;
      window.__schulappMail = true;
      var H = window.webkit && webkit.messageHandlers && webkit.messageHandlers.schulappMail;
      if (!H) return;
      function sichtbar(el) { return !!(el && (el.offsetWidth || el.offsetHeight || el.getClientRects().length)); }
      function erstes(sel, scope) { return Array.prototype.filter.call((scope || document).querySelectorAll(sel), sichtbar)[0] || null; }
      function pw() { return erstes('#passwordInput,input[type=password]'); }
      function user(p) {
        var scope = (p && p.form) || document;
        return erstes('#userNameInput,#username,input[name=UserName],input[name=username],input[type=email],input[type=text]', scope);
      }
      function setze(el, v) {
        if (!el || !v || el.value) return;
        Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(el, v);
        el.dispatchEvent(new Event('input', {bubbles: true}));
        el.dispatchEvent(new Event('change', {bubbles: true}));
      }
      // Zeigt die Seite schon eine Fehlermeldung (z. B. falsches Kennwort), nicht noch einmal selbst senden.
      function meldetFehler() {
        var e = document.getElementById('errorText') || document.querySelector('.error:not(:empty),[role=alert]');
        return !!(e && sichtbar(e) && (e.textContent || '').trim());
      }
      function absenden(p) {
        // AD FS: „Anmelden“ ist ein <span id="submitButton" role="button">, Outlook: .signinbutton.
        var b = erstes('#submitButton,.signinbutton,[onclick*="clkLgn"],button[type=submit],input[type=submit]');
        if (b) b.click(); else if (p.form) p.form.submit();
      }
      var p = pw();
      var u = user(p);
      if (!p) {
        // Zweistufige Anmeldung: erst nur der Benutzername mit „Weiter“.
        var weiter = erstes('#nextButton');
        if (!u || !weiter) return;
        H.postMessage({t: 'benutzer'}).then(function (c) {
          if (!c) return;
          setze(u, c.user);
          if (c.submit && u.value && !meldetFehler()) setTimeout(function () { weiter.click(); }, 400);
        }).catch(function () {});
        return;
      }
      H.postMessage({t: 'get'}).then(function (c) {
        if (!c) return;
        setze(u, c.user); setze(p, c.pass);
        // „Angemeldet bleiben“, falls die Anmeldeseite das anbietet.
        var kmsi = erstes('#kmsiInput');
        if (kmsi && !kmsi.checked) kmsi.click();
        if (c.submit && (!u || u.value) && p.value && !meldetFehler()) setTimeout(function () { absenden(p); }, 400);
      }).catch(function () {});
      var gesendet = '';
      function merken() {
        var uv = u ? u.value.trim() : '', pv = p.value;
        if (!uv || !pv || uv + '\n' + pv === gesendet) return;
        gesendet = uv + '\n' + pv;
        H.postMessage({t: 'save', user: uv, pass: pv}).catch(function () {});
      }
      document.addEventListener('submit', merken, true);
      document.addEventListener('click', function (e) {
        if (e.target.closest && e.target.closest('#submitButton,.signinbutton,button,input[type=submit],[role=button]')) merken();
      }, true);
      document.addEventListener('keydown', function (e) {
        if (e.key === 'Enter' && e.target && e.target.tagName === 'INPUT') merken();
      }, true);
    })();
    """#
}

#if os(macOS)
struct MailWebView: NSViewRepresentable {
    let browser: MailBrowser
    func makeNSView(context: Context) -> WKWebView { browser.webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#else
struct MailWebView: UIViewRepresentable {
    let browser: MailBrowser
    func makeUIView(context: Context) -> WKWebView { browser.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#endif

struct MailView: View {
    @ObservedObject private var browser = MailBrowser.shared

    var body: some View {
        MailWebView(browser: browser)
            .onAppear { browser.ladeStart() }
            .navigationTitle("Dienstmail")
            .toolbar {
                ToolbarItemGroup(placement: .navigation) {
                    Button { browser.webView.goBack() } label: { Label("Zurück", systemImage: "chevron.left") }
                        .disabled(!browser.kannZurueck)
                    Button { browser.webView.goForward() } label: { Label("Vor", systemImage: "chevron.right") }
                        .disabled(!browser.kannVor)
                }
                ToolbarItemGroup {
                    Button { browser.posteingang() } label: { Label("Posteingang", systemImage: "tray") }
                    Button { browser.webView.reload() } label: { Label("Neu laden", systemImage: "arrow.clockwise") }
                }
            }
    }
}

/// Heute-Kachel „Neue Mails“: ungelesene Mails im Posteingang der Dienstmail.
struct NeueMailsKachel: View {
    @ObservedObject private var mail = MailBrowser.shared
    @Environment(\.kachelGroesse) private var groesse
    @Environment(\.kachelFarbe) private var farbe
    /// Wie im Widget nur die neuesten Mails zeigen.
    private var zeilen: Int { min(groesse.listenZeilen, 3) }
    var oeffnen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch mail.zustand {
            case .anmelden:
                Text("Nicht angemeldet.").foregroundStyle(.secondary)
                Button("Dienstmail öffnen und anmelden", action: oeffnen)
            case .unbekannt:
                HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Dienstmail wird geladen …") }
                    .foregroundStyle(.secondary)
            case .angemeldet:
                let n = mail.ungelesen ?? 0
                // Große Zahl wie im Apple-Widget.
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(n)").font(.system(size: 44, weight: .semibold)).monospacedDigit()
                    Text(n == 1 ? "neue Mail" : "neue Mails")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if n > 0 {
                    ForEach(Array(mail.neue.prefix(zeilen))) { m in
                        Button { mail.oeffne(m); oeffnen() } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Circle().fill(farbe).frame(width: 7, height: 7)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(m.von).font(.subheadline.bold()).lineLimit(1)
                                    Text(m.betreff).font(.subheadline).foregroundStyle(.secondary).lineLimit(groesse.istHoch ? 2 : 1)
                                }
                                Spacer(minLength: 4)
                                if let z = m.zeit {
                                    Text(Calendar.current.isDateInToday(z)
                                         ? z.formatted(date: .omitted, time: .shortened)
                                         : z.formatted(.dateTime.day().month()))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    WeitereHinweis(anzahl: mail.neue.count - zeilen, aktion: oeffnen)
                }
            }
        }
        .onAppear { mail.ladeStart() }
    }
}
