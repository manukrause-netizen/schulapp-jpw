import Foundation
import SwiftUI

/// Phase 1: Prüft Schritt für Schritt, ob die Sync-Datei im persönlichen ByCS-Drive
/// per WebDAV gelesen und geschrieben werden kann. Verwendet nur erfundene Testdaten.
@MainActor
final class SyncTest: ObservableObject {
    struct Step: Identifiable {
        enum State { case running, ok, warn, fail }
        let id = UUID()
        let title: String
        var state: State
        var detail: String
    }

    @Published var steps: [Step] = []
    @Published var probe: [ServerProbe.Result] = []
    @Published var running = false

    static let folder = "SchulApp-Test"
    static let file = "SchulApp-Test/sync-test.sync"

    private func add(_ title: String) -> Int {
        steps.append(Step(title: title, state: .running, detail: ""))
        return steps.count - 1
    }

    private func finish(_ i: Int, _ state: Step.State, _ detail: String) {
        steps[i].state = state
        steps[i].detail = detail
    }

    func runProbe(host: String) async {
        running = true
        probe = []
        probe = await ServerProbe.run(host: host)
        running = false
    }

    func run(base: String, user: String, password: String, syncPassword: String) async {
        running = true
        steps = []
        defer { running = false }

        guard let dav = WebDAVClient(baseString: base, user: user, password: password) else {
            let i = add("WebDAV-Adresse prüfen")
            finish(i, .fail, "Die Adresse muss mit https:// beginnen.")
            return
        }

        // 1. Anmeldung
        var i = add("Anmelden (PROPFIND auf den Hauptordner)")
        do {
            let r = try await dav.propfind("", depth: 0)
            switch r.status {
            case 207: finish(i, .ok, "Angemeldet. WebDAV ist erreichbar.")
            case 401: finish(i, .fail, "401: Anmeldung abgelehnt. Benutzername oder App-Passwort falsch, oder der Server erlaubt keine Anmeldung per Passwort (nur über die ByCS-Anmeldeseite)."); return
            case 403: finish(i, .fail, "403: Zugriff verboten. WebDAV ist für dieses Konto vermutlich gesperrt."); return
            case 404: finish(i, .fail, "404: Unter dieser Adresse gibt es kein WebDAV. Adresse prüfen."); return
            default: finish(i, .fail, "Antwort \(r.status): \(Self.snippet(r.data))"); return
            }
        } catch {
            finish(i, .fail, error.localizedDescription); return
        }

        // 2. Testordner
        i = add("Ordner „\(Self.folder)“ anlegen")
        do {
            let r = try await dav.mkcol(Self.folder)
            if r.status == 201 { finish(i, .ok, "Ordner angelegt.") }
            else if r.status == 405 { finish(i, .ok, "Ordner gibt es schon.") }
            else { finish(i, .fail, "Antwort \(r.status): \(Self.snippet(r.data))"); return }
        } catch { finish(i, .fail, error.localizedDescription); return }

        // 3. Verschlüsselt hochladen
        let sample = Self.sampleJSON()
        var etag: String?
        i = add("Verschlüsselte Testdatei hochladen")
        do {
            let enc = try SyncCrypto.encrypt(sample, password: syncPassword)
            let r = try await dav.put(Self.file, data: enc)
            etag = r.etag
            if (200...204).contains(r.status) {
                finish(i, etag == nil ? .warn : .ok,
                       "\(enc.count) Byte hochgeladen." + (etag == nil ? " Der Server liefert kein ETag, Konfliktschutz muss anders laufen." : " ETag \(etag!)"))
            } else { finish(i, .fail, "Antwort \(r.status): \(Self.snippet(r.data))"); return }
        } catch { finish(i, .fail, error.localizedDescription); return }

        // 4. Lesen und entschlüsseln
        i = add("Testdatei lesen und entschlüsseln")
        do {
            let r = try await dav.get(Self.file)
            guard r.status == 200 else { finish(i, .fail, "Antwort \(r.status)"); return }
            let plain = try SyncCrypto.decrypt(r.data, password: syncPassword)
            if etag == nil { etag = r.etag }
            finish(i, plain == sample ? .ok : .fail, plain == sample ? "Inhalt stimmt überein." : "Inhalt weicht ab.")
        } catch { finish(i, .fail, error.localizedDescription); return }

        // 5. Falsches Passwort wird erkannt
        i = add("Falsches Sync-Passwort wird abgewiesen")
        do {
            let r = try await dav.get(Self.file)
            _ = try SyncCrypto.decrypt(r.data, password: syncPassword + "x")
            finish(i, .fail, "Datei ließ sich mit falschem Passwort öffnen.")
        } catch { finish(i, .ok, "Abgewiesen: \(error.localizedDescription)") }

        // 6. Konfliktschutz
        i = add("Konfliktschutz (Hochladen mit veraltetem ETag)")
        do {
            let r = try await dav.put(Self.file, data: Data("x".utf8), ifMatch: "\"veraltet-0000\"")
            if r.status == 412 { finish(i, .ok, "412: Server verhindert Überschreiben einer geänderten Datei.") }
            else { finish(i, .warn, "Antwort \(r.status): Server prüft If-Match nicht. Abgleich muss vor jedem Hochladen neu lesen.") }
            if let etag {
                let ok = try await dav.put(Self.file, data: try SyncCrypto.encrypt(sample, password: syncPassword), ifMatch: etag)
                if ![200, 201, 204, 412].contains(ok.status) {
                    finish(i, .warn, steps[i].detail + " Hochladen mit gültigem ETag: \(ok.status)")
                }
            }
        } catch { finish(i, .fail, error.localizedDescription) }

        // 7. Aufräumen
        i = add("Testdatei und Ordner wieder löschen")
        do {
            let a = try await dav.delete(Self.file)
            let b = try await dav.delete(Self.folder)
            finish(i, (200...204).contains(a.status) && (200...204).contains(b.status) ? .ok : .warn,
                   "Antworten \(a.status) / \(b.status)")
        } catch { finish(i, .warn, error.localizedDescription) }
    }

    var report: String {
        var s = "SchulApp V2 – Sync-Test\n"
        for p in probe { s += "[Server] \(p.path): \(p.status.map(String.init) ?? "–") \(p.summary.prefix(200))\n" }
        for st in steps { s += "[\(st.state)] \(st.title): \(st.detail)\n" }
        return s
    }

    nonisolated static func snippet(_ d: Data) -> String {
        String(decoding: d.prefix(200), as: UTF8.self).replacingOccurrences(of: "\n", with: " ")
    }

    /// Erfundene Testdaten, keine echten Schülerdaten.
    nonisolated static func sampleJSON() -> Data {
        let obj: [String: Any] = [
            "format": "schulapp-v2-test",
            "erstellt": ISO8601DateFormatter().string(from: Date()),
            "hausaufgaben": [["klasse": "7a", "fach": "Mathematik", "text": "Buch S. 42 Nr. 3", "faellig": "2026-12-14"]],
            "proben": [["klasse": "7a", "fach": "Deutsch", "art": "Probe", "datum": "2026-12-18"]],
            "beispielschueler": ["Max Mustermann", "Erika Musterfrau"]
        ]
        return (try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])) ?? Data()
    }
}
