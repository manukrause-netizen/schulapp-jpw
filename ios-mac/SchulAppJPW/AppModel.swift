import Combine
import SwiftUI
import WebKit
#if os(macOS)
import AppKit
#endif

/// Hält die Haupt-WebView (damit ihr Zustand nie verloren geht), die Direktlinks und die geöffneten Dienste.
/// Die Leiste oben zeigt immer: SchulApp, alle Direktlinks des Schnellzugriffs, dahinter sonstige offene Seiten.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    let mainWeb = MainWebController()

    /// Direktlinks aus dem Schnellzugriff der Lehrer-App.
    @Published private(set) var quickLinks: [QuickLink] = []
    /// Geöffnete Seiten. Jede bleibt geladen, bis sie geschlossen wird.
    @Published private(set) var tabs: [BrowserModel] = []
    /// Angezeigte Seite. nil = die Lehrer-App.
    /// Jeder Wechsel wird der Lehrer-App gemeldet, damit das passende Modul markiert ist.
    @Published private(set) var selected: BrowserModel? {
        didSet { if oldValue !== selected { syncNav() } }
    }
    /// Neues Design: Widget-Übersicht eingeblendet.
    @Published var showWidgets = false
    /// Neues Design: schwebendes Fenster auf ganze Größe vergrößert.
    @Published var panelExpanded = false
    /// Design „Module“: Breite der Seitenleiste der Lehrer-App (0 = ausgeblendet, z. B. iPhone).
    @Published var sidebarInset: CGFloat = 0
    /// Design „Module“: angezeigter Schulmanager-Bereich (z. B. „sm-fehlzeiten“), nil = Klassenbuch.
    private var smKey: String?
    /// Name des angezeigten Schulmanager-Bereichs (z. B. „Nachrichten“), nil = Klassenbuch.
    private var smSection: String?
    /// Schulfarbe der Lehrer-App (--accentFill), für die Leiste über geöffneten Diensten.
    @Published private(set) var accent = Color(hex: 0x4B7A69)
    /// Design „Module“: Auswahl der Darstellung („…“ neben „Direktlinks“).
    @Published var showDesignMenu = false

    private var refreshTimer: Timer?

    private init() {
        // Änderungen am Schnellzugriff (Einstellungen der Lehrer-App) regelmäßig übernehmen.
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshQuickLinks() }
        }
    }

    /// Überschrift in der Leiste eines geöffneten Dienstes (Design „Module“).
    func heading(for tab: BrowserModel) -> String {
        if tab.linkID == "sm" { return "Schulmanager · " + (smSection ?? "Klassenbuch") }
        if let id = tab.linkID, let link = quickLinks.first(where: { $0.id == id }) { return link.shortName }
        return tab.icon.name
    }

    /// Liest die Schulfarbe aus der Lehrer-App (ändert sich, wenn die Lehrkraft sie in den Einstellungen anpasst).
    func refreshAccent() {
        let js = """
        (function(){try{var e=document.createElement('span');e.style.color='var(--accentFill)';document.body.appendChild(e);
        var c=getComputedStyle(e).color;e.remove();var n=(c.match(/[\\d.]+/g)||[]).map(Number);
        if(n.length<3)return null;if(/^color\\(/.test(c))n=n.slice(0,3).map(function(x){return x*255});
        return [n[0],n[1],n[2]];}catch(_){return null}})()
        """
        mainWeb.webView.evaluateJavaScript(js) { [weak self] result, _ in
            MainActor.assumeIsolated {
                guard let self, let rgb = result as? [NSNumber], rgb.count == 3 else { return }
                let color = Color(red: rgb[0].doubleValue / 255, green: rgb[1].doubleValue / 255, blue: rgb[2].doubleValue / 255)
                if color != self.accent { self.accent = color }
            }
        }
    }

    func refreshQuickLinks() {
        refreshAccent()
        mainWeb.webView.evaluateJavaScript(QuickLink.readScript) { [weak self] result, _ in
            MainActor.assumeIsolated {
                guard let self, let links = QuickLink.parse(result), links != self.quickLinks else { return }
                self.quickLinks = links
            }
        }
    }

    // MARK: Öffnen

    /// Direktlink aus der Leiste: offenen Dienst anzeigen oder neu öffnen.
    func open(_ link: QuickLink) {
        if link.id == "sm" { smKey = nil; smSection = nil }
        if let tab = tab(for: link) {
            selected = tab
            return
        }
        switch LinkPolicy.route(link.url) {
        case .inApp(let url):
            present(BrowserModel(url: url), linkID: link.id)
        case .safari(let url):
            Platform.openInSafari(url)
        case .system(let url):
            Platform.openExternally(url)
        case .app, .inline:
            showApp()
        }
    }

    /// Link aus der Lehrer-App. Ist derselbe Dienst schon offen, wird er dort geöffnet.
    func openInApp(_ url: URL) {
        let link = matchingLink(url)
        if link?.id == "sm" { smKey = nil; smSection = nil }
        if let link, let tab = tab(for: link) {
            tab.webView.load(URLRequest(url: url))
            selected = tab
            return
        }
        let host = url.host?.lowercased()
        if link == nil, let host, let tab = tabs.first(where: { $0.linkID == nil && $0.webView.url?.host?.lowercased() == host }) {
            tab.webView.load(URLRequest(url: url))
            selected = tab
            return
        }
        present(BrowserModel(url: url), linkID: link?.id)
    }

    /// Fügt eine Seite hinzu und zeigt sie an.
    func present(_ model: BrowserModel, linkID: String? = nil, parentLinkID: String? = nil) {
        model.linkID = linkID ?? model.url.flatMap { matchingLink($0)?.id } ?? parentLinkID
        // Seiten ohne Zuordnung (z. B. Anmeldefenster): nach dem Laden erneut prüfen, damit das Modul markiert wird.
        model.onNavigate = { [weak self, weak model] in
            guard let self, let model, model.linkID == nil, let url = model.url,
                  let id = self.matchingLink(url)?.id else { return }
            model.linkID = id
            self.syncNav()
        }
        model.onClose = { [weak self, weak model] in
            guard let self, let model else { return }
            self.close(model)
        }
        model.onUnreadChange = { [weak self] in self?.updateBadge() }
        tabs.append(model)
        showWidgets = false
        selected = model
        syncNav()
    }

    func tab(for link: QuickLink) -> BrowserModel? {
        tabs.first { $0.linkID == link.id }
    }

    /// Offene Seiten, die zu keinem Direktlink gehören (z. B. Links aus der Lehrer-App, Anmelde-Fenster).
    var otherTabs: [BrowserModel] {
        let ids = Set(quickLinks.map(\.id))
        return tabs.filter { $0.linkID == nil || !ids.contains($0.linkID!) }
    }

    private func matchingLink(_ url: URL) -> QuickLink? {
        let target = LinkPolicy.onlineURL(url)
        guard let host = target.host?.lowercased() else { return nil }
        return quickLinks.first { LinkPolicy.onlineURL($0.url).host?.lowercased() == host }
    }

    // MARK: Wechseln und Schließen

    func select(_ model: BrowserModel) {
        if tabs.contains(where: { $0 === model }) { selected = model }
        syncNav()
    }

    /// Schulmanager-Bereich als eigenes Modul (Nachrichten, Elternbriefe, Fehlzeiten, Beurlaubung).
    func openSchulmanager(section: String, key: String) {
        guard let link = quickLinks.first(where: { $0.id == "sm" }) else {
            open(linkID: "sm")
            return
        }
        var start = URLComponents()
        start.scheme = link.url.scheme ?? "https"
        start.host = link.url.host ?? "login.schulmanager-online.de"
        start.path = "/"
        let startURL = start.url ?? link.url
        smKey = key
        smSection = section
        if let tab = tab(for: link) {
            tab.openMenuItem(section, start: startURL)
            selected = tab
            syncNav()
        } else {
            let model = BrowserModel(url: startURL)
            present(model, linkID: "sm")
            model.openMenuItem(section, start: startURL, load: false)
        }
    }

    /// Direktlink per ID öffnen (Seitenleiste der Lehrer-App im Design „Module“).
    func open(linkID: String) {
        if let link = quickLinks.first(where: { $0.id == linkID }) {
            open(link)
            return
        }
        // Liste noch nicht gelesen: erst holen, dann öffnen.
        mainWeb.webView.evaluateJavaScript(QuickLink.readScript) { [weak self] result, _ in
            MainActor.assumeIsolated {
                guard let self, let links = QuickLink.parse(result) else { return }
                self.quickLinks = links
                if let link = links.first(where: { $0.id == linkID }) { self.open(link) }
            }
        }
    }

    /// Teilt der Lehrer-App mit, welcher Direktlink gerade angezeigt wird und welche Zähler es gibt.
    func syncNav() {
        let modules = AppDesign.current == .modules
        var active: String? = modules ? selected?.linkID : nil
        if active == "sm", let smKey { active = smKey }
        var badge: [String: Any] = [:]
        for tab in tabs {
            guard let id = tab.linkID else { continue }
            if let n = tab.unread { badge[id] = n > 99 ? "99+" : String(n) } else if tab.hasActivity { badge[id] = "•" }
        }
        let state: [String: Any] = ["modules": modules, "active": active ?? NSNull(), "badge": badge]
        guard let data = try? JSONSerialization.data(withJSONObject: state),
              let json = String(data: data, encoding: .utf8) else { return }
        mainWeb.webView.evaluateJavaScript(
            "window.SCHULAPP_NAV=\(json);try{renderNav();navReportSide()}catch(e){}", completionHandler: nil)
    }

    /// Zurück zur Lehrer-App; die Seiten bleiben geladen.
    func showApp() {
        selected = nil
        refreshQuickLinks()
        syncNav()
    }

    func close(_ model: BrowserModel) {
        guard let index = tabs.firstIndex(where: { $0 === model }) else { return }
        model.webView.stopLoading()
        tabs.remove(at: index)
        if selected === model { selected = nil }
        updateBadge()
        syncNav()
    }

    func closeAll() {
        tabs.forEach { $0.webView.stopLoading() }
        tabs.removeAll()
        selected = nil
        updateBadge()
        syncNav()
    }

    // MARK: Zähler

    var totalUnread: Int { tabs.reduce(0) { $0 + ($1.unread ?? 0) } }

    /// Mac: Zahl am Dock-Symbol (nur solange die App läuft).
    private func updateBadge() {
        syncNav()
        #if os(macOS)
        let total = totalUnread
        if total > 0 {
            NSApp.dockTile.badgeLabel = String(total)
        } else {
            NSApp.dockTile.badgeLabel = tabs.contains(where: { $0.hasActivity }) ? "•" : nil
        }
        #endif
    }
}
