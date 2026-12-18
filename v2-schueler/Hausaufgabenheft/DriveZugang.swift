import SwiftUI
import WebKit

/// Anmeldung bei ByCS-Drive und Abruf der Klassen-Spaces „Hausaufgaben <Klasse>“.
/// Die Anmeldung läuft über die ByCS-Seite in einem Browserfenster der App; die App sieht nie das Passwort.
/// Danach liest sie mit dem Anmeldetoken der Seite nur die Dateien in den Klassen-Spaces (nur Leserechte).
@MainActor
final class DriveZugang: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    static let basis = "https://7743.drive.bycs.de"
    static let start = URL(string: "https://7743.drive.bycs.de/files/spaces/personal/")!

    enum Zustand: Equatable { case unbekannt, pruefe, abgemeldet, angemeldet }

    let webView: WKWebView
    @Published private(set) var zustand: Zustand = .unbekannt
    @Published private(set) var laedt = false
    @Published private(set) var fehler: String?
    /// Anmeldefenster zeigen (wenn ein Abruf an der fehlenden Anmeldung scheitert).
    @Published var anmeldungZeigen = false
    private var geladen = false

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = "Version/18.0 Safari/605.1.15"
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
    }

    private func ladeStart() {
        guard !geladen else { return }
        geladen = true
        webView.load(URLRequest(url: Self.start))
    }

    /// Anmeldetoken der Drive-Seite; nil, solange niemand angemeldet ist.
    func token() async -> String? {
        let js = "(()=>{const k=Object.keys(sessionStorage).find(e=>e.startsWith('oc_oAuth.user'));return k?JSON.parse(sessionStorage.getItem(k)).access_token:null})()"
        return try? await webView.evaluateJavaScript(js) as? String
    }

    /// Wartet bis zu `sekunden` auf ein Token (die Seite meldet sich nach dem Laden selbst wieder an).
    private func warteAufToken(_ sekunden: Double) async -> String? {
        ladeStart()
        let ende = Date().addingTimeInterval(sekunden)
        while Date() < ende {
            if let t = await token(), !t.isEmpty { return t }
            // Landet die Seite auf der ByCS-Anmeldung, ist niemand angemeldet: nicht länger warten.
            if !webView.isLoading, let host = webView.url?.host, host.hasPrefix("auth.") { return nil }
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        return nil
    }

    /// Nur nachsehen, ob schon jemand angemeldet ist (Ersteinrichtung), ohne Dateien zu laden.
    func pruefen() async {
        guard zustand != .angemeldet, !laedt else { return }
        zustand = .pruefe
        zustand = await warteAufToken(8) != nil ? .angemeldet : .abgemeldet
    }

    /// Nach dem Anmelden im Fenster: Token abwarten, Fenster schließen.
    func anmeldungBeobachten() async {
        while anmeldungZeigen {
            if let t = await token(), !t.isEmpty {
                zustand = .angemeldet
                anmeldungZeigen = false
                return
            }
            try? await Task.sleep(nanoseconds: 700_000_000)
        }
    }

    /// Abmelden: Browser-Speicher von ByCS löschen.
    func abmelden() async {
        let typen = WKWebsiteDataStore.allWebsiteDataTypes()
        let store = WKWebsiteDataStore.default()
        let eintraege = await store.dataRecords(ofTypes: typen)
        await store.removeData(ofTypes: typen, for: eintraege.filter { $0.displayName.contains("bycs") })
        geladen = false
        zustand = .abgemeldet
        webView.load(URLRequest(url: URL(string: "about:blank")!))
    }

    // MARK: Abruf

    private func anfrage(_ url: URL, token: String, methode: String = "GET", header: [String: String] = [:]) async throws -> (Data, Int) {
        var r = URLRequest(url: url)
        r.httpMethod = methode
        r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        for (k, v) in header { r.setValue(v, forHTTPHeaderField: k) }
        r.cachePolicy = .reloadIgnoringLocalCacheData
        r.timeoutInterval = 20
        let (d, a) = try await URLSession.shared.data(for: r)
        return (d, (a as? HTTPURLResponse)?.statusCode ?? 0)
    }

    struct Ergebnis {
        var feeds: [String: Klassenfeed]
        var klasse: String?
    }

    enum AbrufFehler: LocalizedError {
        case nichtAngemeldet, keinSpace, server(Int)
        var errorDescription: String? {
            switch self {
            case .nichtAngemeldet: return "Bitte melde dich mit deinem ByCS-Konto an."
            case .keinSpace: return "Für deine Klasse gibt es noch keinen Ordner „Hausaufgaben …“. Frag deine Klassenleitung."
            case let .server(c): return "ByCS-Drive antwortet nicht (Fehler \(c)). Versuch es später noch einmal."
            }
        }
    }

    /// Liest alle Dateien aus den Spaces „Hausaufgaben …“, in denen das Kind Mitglied ist.
    func abrufen() async throws -> Ergebnis {
        laedt = true
        defer { laedt = false }
        if zustand != .angemeldet { zustand = .pruefe }
        guard let t = await warteAufToken(zustand == .angemeldet ? 6 : 15) else {
            zustand = .abgemeldet
            throw AbrufFehler.nichtAngemeldet
        }
        zustand = .angemeldet
        let (d, code) = try await anfrage(URL(string: Self.basis + "/graph/v1.0/me/drives")!, token: t)
        if code == 401 { zustand = .abgemeldet; throw AbrufFehler.nichtAngemeldet }
        guard (200..<300).contains(code) else { throw AbrufFehler.server(code) }
        let werte = ((try? JSONSerialization.jsonObject(with: d)) as? [String: Any])?["value"] as? [[String: Any]] ?? []
        var spaces: [(name: String, dav: String)] = []
        for w in werte {
            guard w["driveType"] as? String == "project", let name = w["name"] as? String,
                  Klassenfeed.klasse(ausSpace: name) != nil,
                  let root = w["root"] as? [String: Any], root["deleted"] == nil,
                  var dav = root["webDavUrl"] as? String else { continue }
            while dav.hasSuffix("/") { dav.removeLast() }
            spaces.append((name, dav))
        }
        guard !spaces.isEmpty else { throw AbrufFehler.keinSpace }

        var feeds: [String: Klassenfeed] = [:]
        for s in spaces {
            let (x, c) = try await anfrage(URL(string: s.dav + "/")!, token: t, methode: "PROPFIND", header: ["Depth": "1"])
            guard (200..<300).contains(c) else { continue }
            let p = DateiListe()
            let parser = XMLParser(data: x)
            parser.shouldProcessNamespaces = true
            parser.delegate = p
            parser.parse()
            for href in p.hrefs where href.lowercased().hasSuffix(Klassenfeed.dateiEndung) {
                let name = (href.removingPercentEncoding ?? href).components(separatedBy: "/").last ?? href
                guard let url = URL(string: s.dav + "/" + (href.components(separatedBy: "/").last ?? "")) else { continue }
                let (inhalt, c2) = try await anfrage(url, token: t)
                guard (200..<300).contains(c2), let f = Klassenfeed.lesen(inhalt) else { continue }
                feeds[s.name + "/" + name] = f
            }
        }
        let klasse = spaces.compactMap { Klassenfeed.klasse(ausSpace: $0.name) }.sorted().first
        return Ergebnis(feeds: feeds, klasse: klasse)
    }

    // MARK: WKNavigationDelegate / WKUIDelegate

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }
}

/// Liest die Dateinamen aus der WebDAV-Antwort (PROPFIND).
final class DateiListe: NSObject, XMLParserDelegate {
    var hrefs: [String] = []
    private var text = ""
    private var inHref = false

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String] = [:]) {
        if name == "href" { inHref = true; text = "" }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { if inHref { text += string } }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == "href" {
            inHref = false
            let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.hasSuffix("/") { hrefs.append(t) }
        }
    }
}

/// Anmeldefenster: die ByCS-Seite. Schließt sich von selbst, sobald die Anmeldung geklappt hat.
struct AnmeldungView: View {
    @EnvironmentObject private var drive: DriveZugang
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Text("Melde dich mit deinem ByCS-Konto an (wie im Unterricht). Danach schließt sich dieses Fenster von selbst.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                WebAnsicht(webView: drive.webView)
            }
            .navigationTitle("ByCS-Anmeldung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
            }
        }
        .task {
            if drive.webView.url == nil || drive.webView.url?.absoluteString == "about:blank" {
                drive.webView.load(URLRequest(url: DriveZugang.start))
            }
            await drive.anmeldungBeobachten()
        }
    }
}

struct WebAnsicht: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
