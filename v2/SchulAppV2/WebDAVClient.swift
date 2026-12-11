import Foundation

/// Schlanker WebDAV-Client für die Sync-Datei im persönlichen ByCS-Drive.
/// Anmeldung per HTTP Basic mit Benutzername und App-Passwort (bzw. App-Token).
struct WebDAVClient {
    struct Response {
        let status: Int
        let data: Data
        let etag: String?
        let headers: [AnyHashable: Any]
    }

    enum Failure: LocalizedError {
        case badURL
        case noHTTP
        var errorDescription: String? {
            switch self {
            case .badURL: return "Die WebDAV-Adresse ist ungültig."
            case .noHTTP: return "Keine gültige Antwort vom Server."
            }
        }
    }

    /// Basisadresse, z. B. https://…drive.bycs.de/remote.php/webdav/ (endet mit /)
    let base: URL
    let user: String
    let password: String

    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 30
        c.httpCookieStorage = nil
        c.urlCache = nil
        return URLSession(configuration: c)
    }()

    init?(baseString: String, user: String, password: String) {
        var s = baseString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.hasSuffix("/") { s += "/" }
        guard let u = URL(string: s), u.scheme == "https" else { return nil }
        base = u
        self.user = user
        self.password = password
    }

    func url(_ path: String) -> URL {
        let escaped = path.split(separator: "/").map {
            String($0).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? String($0)
        }.joined(separator: "/")
        return URL(string: escaped, relativeTo: base)?.absoluteURL ?? base
    }

    private func request(_ method: String, _ path: String, body: Data? = nil, headers: [String: String] = [:]) async throws -> Response {
        var r = URLRequest(url: url(path))
        r.httpMethod = method
        r.cachePolicy = .reloadIgnoringLocalCacheData
        let token = Data("\(user):\(password)".utf8).base64EncodedString()
        r.setValue("Basic \(token)", forHTTPHeaderField: "Authorization")
        for (k, v) in headers { r.setValue(v, forHTTPHeaderField: k) }
        r.httpBody = body
        let (data, resp) = try await Self.session.data(for: r)
        guard let http = resp as? HTTPURLResponse else { throw Failure.noHTTP }
        return Response(status: http.statusCode, data: data,
                        etag: http.value(forHTTPHeaderField: "ETag"),
                        headers: http.allHeaderFields)
    }

    func propfind(_ path: String, depth: Int = 0) async throws -> Response {
        let body = """
        <?xml version="1.0" encoding="utf-8"?>
        <d:propfind xmlns:d="DAV:"><d:prop><d:getetag/><d:getlastmodified/><d:resourcetype/><d:quota-available-bytes/></d:prop></d:propfind>
        """
        return try await request("PROPFIND", path, body: Data(body.utf8),
                                 headers: ["Depth": String(depth), "Content-Type": "application/xml; charset=utf-8"])
    }

    func mkcol(_ path: String) async throws -> Response { try await request("MKCOL", path) }

    func get(_ path: String) async throws -> Response { try await request("GET", path) }

    /// Lädt hoch. Mit ifMatch nur, wenn die Datei seitdem unverändert ist (sonst 412).
    /// Mit ifNoneMatch "*" nur, wenn die Datei noch nicht existiert.
    func put(_ path: String, data: Data, ifMatch: String? = nil, ifNoneMatch: String? = nil) async throws -> Response {
        var h = ["Content-Type": "application/octet-stream"]
        if let ifMatch { h["If-Match"] = ifMatch }
        if let ifNoneMatch { h["If-None-Match"] = ifNoneMatch }
        return try await request("PUT", path, body: data, headers: h)
    }

    func delete(_ path: String) async throws -> Response { try await request("DELETE", path) }
}

/// Unangemeldete Abfragen, um herauszufinden, welche Software hinter ByCS-Drive läuft
/// und welche Anmeldewege sie anbietet.
enum ServerProbe {
    struct Result: Identifiable {
        let id = UUID()
        let path: String
        let status: Int?
        let summary: String
    }

    static func run(host: String) async -> [Result] {
        let paths = ["status.php",
                     ".well-known/openid-configuration",
                     "ocs/v1.php/cloud/capabilities?format=json",
                     "remote.php/webdav/",
                     "remote.php/dav/files/"]
        var out: [Result] = []
        for p in paths {
            guard let u = URL(string: "https://\(host)/\(p)") else { continue }
            var r = URLRequest(url: u)
            r.timeoutInterval = 20
            r.setValue("application/json", forHTTPHeaderField: "Accept")
            do {
                let (data, resp) = try await URLSession(configuration: .ephemeral).data(for: r)
                let st = (resp as? HTTPURLResponse)?.statusCode
                let auth = (resp as? HTTPURLResponse)?.value(forHTTPHeaderField: "WWW-Authenticate")
                var text = String(decoding: data.prefix(400), as: UTF8.self)
                    .replacingOccurrences(of: "\n", with: " ")
                if let auth { text = "WWW-Authenticate: \(auth) · " + text }
                out.append(Result(path: p, status: st, summary: text.isEmpty ? "(leer)" : text))
            } catch {
                out.append(Result(path: p, status: nil, summary: error.localizedDescription))
            }
        }
        return out
    }
}
