import SwiftUI
import Network
#if os(iOS)
import UIKit
#endif

/// Abstimmen am eigenen Gerät: Das Lehrergerät liefert im selben WLAN eine kleine Webseite mit Frage und
/// Antworten aus (QR-Code auf der Tafel). Kein Internet, kein fremder Dienst, keine Namen.
/// Je Gerät zählt eine Stimme. Dafür bekommt der Browser eine Zufallsnummer als Cookie; die Zuordnung
/// Gerät → Antwort steht nur im Arbeitsspeicher und verschwindet mit „Neu“ oder beim Beenden.
/// Erreichbar sind ausschließlich die Abstimmungsseiten, und nur solange der QR-Code angezeigt wird.
@MainActor
final class AbstimmungServer: ObservableObject {
    static let shared = AbstimmungServer()

    /// Baustein, über den gerade abgestimmt wird (nil = aus).
    @Published private(set) var baustein: UUID?
    @Published private(set) var adresse: String?
    @Published private(set) var fehler: String?
    @Published private(set) var geraete: [String: Int] = [:]

    private static let port: NWEndpoint.Port = 8765
    private static let maxVerbindungen = 120
    private static let maxGeraete = 200

    private var listener: NWListener?
    private var code = ""
    private var runde = 1
    private var ausgegeben: Set<String> = []
    private var verbindungen: [ObjectIdentifier: NWConnection] = [:]
    private var endeTask: Task<Void, Never>?

    private init() {
        #if os(iOS)
        // Im Hintergrund schließt iPadOS offene Anschlüsse: nach der Rückkehr neu öffnen (gleiche Adresse, gleiche Stimmen).
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in
                let s = AbstimmungServer.shared
                if s.baustein != nil { s.oeffnen() }
            }
        }
        #endif
    }

    // MARK: Steuerung

    func starten(_ id: UUID) {
        if baustein != id { neueRunde() }
        baustein = id
        let zeichen = Array("abcdefghjkmnpqrstuvwxyz23456789")
        code = String((0..<4).map { _ in zeichen.randomElement()! })
        oeffnen()
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = true
        #endif
        // Nicht vergessen offen lassen: nach einer Stunde von selbst beenden.
        endeTask?.cancel()
        endeTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_600_000_000_000)
            if !Task.isCancelled { self?.beenden() }
        }
    }

    func beenden() {
        endeTask?.cancel()
        endeTask = nil
        schliessen()
        baustein = nil
        adresse = nil
        fehler = nil
        neueRunde()
        ausgegeben = []
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = false
        #endif
    }

    /// Alle Geräte dürfen wieder abstimmen (die Zähler setzt der Baustein zurück).
    func neueRunde() {
        geraete = [:]
        runde += 1
    }

    private func schliessen() {
        listener?.stateUpdateHandler = nil
        listener?.newConnectionHandler = nil
        listener?.cancel()
        listener = nil
        for v in verbindungen.values { v.cancel() }
        verbindungen = [:]
    }

    private func oeffnen() {
        schliessen()
        fehler = nil
        guard let ip = Self.eigeneAdresse() else {
            adresse = nil
            fehler = "Kein WLAN gefunden. Verbinde dieses Gerät mit dem WLAN und starte neu."
            return
        }
        do {
            let p = NWParameters.tcp
            p.allowLocalEndpointReuse = true
            let l = try NWListener(using: p, on: Self.port)
            l.stateUpdateHandler = { [weak self] z in
                Task { @MainActor in self?.zustand(z, ip: ip) }
            }
            l.newConnectionHandler = { [weak self] v in
                Task { @MainActor in
                    guard let self else { v.cancel(); return }
                    self.annehmen(v)
                }
            }
            listener = l
            l.start(queue: .main)
        } catch {
            fehler = "Die Abstimmung konnte nicht gestartet werden."
        }
    }

    private func zustand(_ z: NWListener.State, ip: String) {
        guard baustein != nil else { return }
        switch z {
        case .ready:
            fehler = nil
            adresse = "http://\(ip):\(Self.port.rawValue)/\(code)"
        case .failed, .waiting:
            adresse = nil
            fehler = "Die Abstimmung ist im WLAN nicht erreichbar. Bitte QR-Code aus- und wieder einschalten."
        default: break
        }
    }

    /// IPv4-Adresse im WLAN/LAN (en0 bevorzugt).
    private static func eigeneAdresse() -> String? {
        var liste: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&liste) == 0 else { return nil }
        defer { freeifaddrs(liste) }
        var gefunden: [(name: String, ip: String)] = []
        var p = liste
        while let i = p {
            defer { p = i.pointee.ifa_next }
            guard let a = i.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET),
                  Int32(i.pointee.ifa_flags) & (IFF_UP | IFF_RUNNING) == (IFF_UP | IFF_RUNNING) else { continue }
            let name = String(cString: i.pointee.ifa_name)
            guard name.hasPrefix("en") || name.hasPrefix("bridge") else { continue }
            var puffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(a, socklen_t(a.pointee.sa_len), &puffer, socklen_t(puffer.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let ip = String(cString: puffer)
            if !ip.hasPrefix("169.254.") { gefunden.append((name, ip)) }
        }
        return (gefunden.first { $0.name == "en0" } ?? gefunden.first { $0.name.hasPrefix("en") } ?? gefunden.first)?.ip
    }

    // MARK: HTTP

    private func annehmen(_ v: NWConnection) {
        guard baustein != nil, verbindungen.count < Self.maxVerbindungen else { v.cancel(); return }
        let id = ObjectIdentifier(v)
        verbindungen[id] = v
        v.start(queue: .main)
        lesen(v, bisher: Data())
        // Hängende Verbindungen nach 10 Sekunden trennen.
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            self?.trennen(v)
        }
    }

    private func trennen(_ v: NWConnection) {
        guard verbindungen.removeValue(forKey: ObjectIdentifier(v)) != nil else { return }
        v.cancel()
    }

    private func lesen(_ v: NWConnection, bisher: Data) {
        v.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] daten, _, fertig, fehler in
            Task { @MainActor in
                guard let self else { v.cancel(); return }
                let alles = bisher + (daten ?? Data())
                if let ende = alles.range(of: Data("\r\n\r\n".utf8)) {
                    self.antworten(v, kopf: String(decoding: alles[..<ende.lowerBound], as: UTF8.self))
                } else if fertig || fehler != nil || alles.count > 8192 {
                    self.trennen(v)
                } else {
                    self.lesen(v, bisher: alles)
                }
            }
        }
    }

    private func antworten(_ v: NWConnection, kopf: String) {
        let zeilen = kopf.components(separatedBy: "\r\n")
        let anfrage = (zeilen.first ?? "").split(separator: " ")
        guard anfrage.count >= 2 else { trennen(v); return }
        let methode = String(anfrage[0])
        let teile = (anfrage[1].split(separator: "?").first ?? "").split(separator: "/").map(String.init)
        guard teile.first == code else { sende(v, "404 Not Found", Self.seite("Seite nicht gefunden", "<p>Bitte scanne den QR-Code an der Tafel noch einmal.</p>")); return }

        let geraet = zeilen.dropFirst()
            .first { $0.lowercased().hasPrefix("cookie:") }
            .flatMap { z in z.dropFirst(7).split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.first { $0.hasPrefix("geraet=") } }
            .map { String($0.dropFirst(7)) }
            .flatMap { ausgegeben.contains($0) ? $0 : nil }

        switch (methode, teile.count) {
        case ("GET", 2) where teile[1] == "stand":
            sende(v, "200 OK", standText, typ: "text/plain")
        case ("POST", 3):
            if let geraet, let r = Int(teile[1]), let i = Int(teile[2]), r == runde { stimme(geraet, i) }
            sende(v, "303 See Other", "", kopfzeilen: ["Location: /\(code)"])
        case ("GET", 1):
            var extra: [String] = []
            var id = geraet
            if id == nil, ausgegeben.count < Self.maxGeraete {
                let neu = UUID().uuidString
                ausgegeben.insert(neu)
                id = neu
                extra = ["Set-Cookie: geraet=\(neu); Path=/; HttpOnly; SameSite=Lax"]
            }
            sende(v, "200 OK", abstimmungsSeite(id), kopfzeilen: extra)
        default:
            sende(v, "404 Not Found", "", typ: "text/plain")
        }
    }

    private func sende(_ v: NWConnection, _ status: String, _ inhalt: String, typ: String = "text/html", kopfzeilen: [String] = []) {
        let koerper = Data(inhalt.utf8)
        let kopf = (["HTTP/1.1 \(status)", "Content-Type: \(typ); charset=utf-8", "Content-Length: \(koerper.count)",
                     "Connection: close", "Cache-Control: no-store", "X-Content-Type-Options: nosniff", "Referrer-Policy: no-referrer",
                     "Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; form-action 'self'"]
                    + kopfzeilen).joined(separator: "\r\n") + "\r\n\r\n"
        v.send(content: Data(kopf.utf8) + koerper, contentContext: .finalMessage, isComplete: true,
               completion: .contentProcessed { [weak self] _ in
                   Task { @MainActor in self?.trennen(v) }
               })
    }

    // MARK: Abstimmung

    /// Der Baustein, solange sein Tafelbild offen ist und nicht gerade bearbeitet wird.
    private var offen: TafelBaustein? {
        guard let id = baustein, let b = TafelSitzung.shared.bild?.bausteine.first(where: { $0.id == id }),
              b.wahl != nil, !TafelSitzung.shared.lauf(id).bearbeiten else { return nil }
        return b
    }

    /// Ändert sich der Text, lädt die Seite auf den Schülergeräten neu.
    private var standText: String {
        guard let b = offen else { return "\(runde)-zu" }
        return "\(runde)-" + String(([b.text ?? ""] + (b.liste ?? [])).joined(separator: "|").unicodeScalars.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1.value) })
    }

    private func stimme(_ geraet: String, _ i: Int) {
        guard let b = offen, let liste = b.liste, liste.indices.contains(i) else { return }
        let alt = geraete[geraet]
        guard alt != i else { return }
        TafelSitzung.shared.baustein(b.id) {
            var z = $0.zaehler ?? []
            while z.count < liste.count { z.append(0) }
            if let alt, z.indices.contains(alt) { z[alt] = max(0, z[alt] - 1) }
            z[i] += 1
            $0.zaehler = z
        }
        geraete[geraet] = i
    }

    private func abstimmungsSeite(_ geraet: String?) -> String {
        let skript = """
        <script>const s=\(Self.js(standText));setInterval(()=>{if(document.hidden)return;fetch('/\(code)/stand',{cache:'no-store'}).then(r=>r.ok?r.text():s).then(t=>{if(t!==s)location.replace('/\(code)')}).catch(()=>{})},3000)</script>
        """
        guard let b = offen else {
            return Self.seite("Gleich geht es los", "<p>Gerade läuft keine Abstimmung. Lass die Seite offen, sie aktualisiert sich von selbst.</p>" + skript)
        }
        guard let geraet else {
            return Self.seite("Abstimmung ist voll", "<p>Es machen schon zu viele Geräte mit. Sag deiner Lehrkraft Bescheid.</p>")
        }
        let gewaehlt = geraete[geraet]
        let knoepfe = (b.liste ?? []).enumerated().map { i, a in
            "<form method=\"post\" action=\"/\(code)/\(runde)/\(i)\"><button\(gewaehlt == i ? " class=\"an\" aria-pressed=\"true\"" : "")>\(gewaehlt == i ? "✓ " : "")\(Self.html(a))</button></form>"
        }.joined()
        let hinweis = gewaehlt == nil ? "Tippe auf deine Antwort." : "Deine Stimme ist gezählt. Du kannst sie noch ändern."
        return Self.seite(b.text ?? "", knoepfe + "<p role=\"status\">\(hinweis)</p>" + skript)
    }

    private static func html(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// `standText` besteht nur aus Ziffern, „-“ und „zu“.
    private static func js(_ s: String) -> String { "'" + s.filter { $0.isLetter || $0.isNumber || $0 == "-" } + "'" }

    private static func seite(_ titel: String, _ inhalt: String) -> String {
        """
        <!DOCTYPE html><html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Abstimmung</title><style>
        :root{color-scheme:light dark;--g:#f4f5f4;--k:#fff;--t:#1c1c1e;--a:#2f5d57;--r:#c9d3d0}
        @media(prefers-color-scheme:dark){:root{--g:#161918;--k:#242927;--t:#f2f4f3;--a:#4f9086;--r:#3c4542}}
        *{box-sizing:border-box}body{margin:0;min-height:100vh;background:var(--g);color:var(--t);font:18px/1.45 -apple-system,system-ui,sans-serif}
        main{max-width:560px;margin:0 auto;padding:32px 20px}h1{font-size:26px;line-height:1.25;margin:0 0 20px;overflow-wrap:anywhere}
        form{margin:0 0 12px}button{width:100%;min-height:60px;padding:14px 18px;border:2px solid var(--r);border-radius:14px;background:var(--k);color:inherit;font-family:inherit;font-size:19px;font-weight:600;line-height:1.3;text-align:left;overflow-wrap:anywhere}
        button.an{background:var(--a);border-color:var(--a);color:#fff}button:focus-visible{outline:3px solid var(--a);outline-offset:3px}
        </style></head><body><main><h1>\(html(titel))</h1>\(inhalt)</main></body></html>
        """
    }
}
