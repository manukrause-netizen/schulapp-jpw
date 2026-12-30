import Foundation
import SwiftUI

extension SyncCrypto.Key: @unchecked Sendable {}

/// Hält alle Daten der App und gleicht sie mit der verschlüsselten Sync-Datei
/// im gewählten ByCS-Drive-Ordner ab (Dateien-App bzw. Finder).
///
/// Ablauf beim Abgleich: Datei lesen → entschlüsseln → mit dem lokalen Stand zusammenführen
/// → nur bei Unterschieden verschlüsselt zurückschreiben. Eine lokale, ebenfalls verschlüsselte
/// Kopie sorgt dafür, dass die App auch ohne Internet funktioniert.
@MainActor
final class SyncStore: ObservableObject {
    enum Zustand: Equatable { case startet, einrichten, bereit }

    @Published private(set) var doc = SyncDocument() {
        didSet {
            // Eigene Stundenzeiten aus der Sync-Datei übernehmen.
            let z = doc.einstellungen.stundenzeiten.map { $0.map { (beginn: $0.beginn, ende: $0.ende) } }
            Schuljahr.stunden = (z?.isEmpty == false ? z : nil) ?? Schuljahr.standardStunden
            Schuljahr.pausen = doc.einstellungen.pausen ?? Schuljahr.standardPausen
            FachFarbe.eigene = doc.einstellungen.fachFarben ?? [:]
            // Schule und Logo für die Exporte.
            Schulprofil.name = doc.einstellungen.zeugnis?.schule ?? ""
            Schulprofil.ort = doc.einstellungen.zeugnis?.ort ?? ""
            Schulprofil.logoDaten = doc.einstellungen.schulLogo
        }
    }
    @Published private(set) var zustand: Zustand = .startet
    @Published private(set) var syncLaeuft = false
    @Published private(set) var letzterSync: Date?
    @Published private(set) var syncFehler: String?
    @Published private(set) var ordnerName: String?
    @Published private(set) var konfliktkopien: [Konfliktkopie] = []

    nonisolated static let dateiname = "SchulApp.sync"

    /// Der gewählte Ort ist entweder ein Ordner (darin liegt SchulApp.sync) oder direkt die Sync-Datei.
    /// Die Datei direkt zu wählen braucht es am iPad: Die ByCS-Drive-App erlaubt in der Dateien-App
    /// keine Ordnerauswahl für andere Apps (Ordner sind dort ausgegraut), Dateien aber schon.
    nonisolated static func istDatei(_ ort: URL) -> Bool { !ort.hasDirectoryPath && ort.pathExtension.lowercased() == "sync" }
    nonisolated static func syncDatei(_ ort: URL) -> URL { istDatei(ort) ? ort : ort.appendingPathComponent(dateiname) }

    /// Dritter Fall: ein Ordner direkt auf dem ByCS-Drive-Server, ohne Dateien-App (Standard am iPad, weil sich
    /// ByCS-Drive dort nicht als Ordner wählen lässt). Als URL „bycs-drive:///Persönlich/<Pfad>“ dargestellt.
    nonisolated static func istServer(_ ort: URL) -> Bool { ort.scheme == serverSchema }
    nonisolated static func serverOrt(_ pfad: String) -> URL? {
        var k = URLComponents()
        k.scheme = serverSchema
        k.host = ""
        k.path = "/Persönlich/" + pfad
        return k.url
    }
    private nonisolated static let serverSchema = "bycs-drive"
    /// Ordner, den die App auf dem Server selbst anlegt.
    nonisolated static let serverOrdner = "SchulApp"
    private static let serverKey = "v2.syncServerOrdner"
    private static let bookmarkKey = "v2.syncOrdner"
    private static let passwortKey = "syncPasswort"

    private var passwort = ""
    private var key: SyncCrypto.Key?
    private var ordner: URL?
    private var geplant: Task<Void, Never>?
    /// Beispieldaten aktiv: nichts speichern, nichts abgleichen.
    private var demo = false

    // MARK: Start

    func start() async {
        guard zustand == .startet else { return }
        #if DEBUG
        // Nur Simulator/Debug: erfundene Beispieldaten für Screenshots (Startargument „-demo YES“), kein Abgleich.
        if UserDefaults.standard.bool(forKey: "demo") {
            demo = true
            doc = Demo.dokument()
            zustand = .bereit
            return
        }
        #endif
        Keychain.entfernen("webdav")   // Eintrag aus dem ersten WebDAV-Test entfernen
        passwort = Keychain.get(Self.passwortKey)
        guard !passwort.isEmpty, let url = Self.ordnerAusLesezeichen() else {
            zustand = .einrichten
            return
        }
        ordner = url
        ordnerName = url.lastPathComponent
        await lokalLaden()
        zustand = .bereit
        // Vor dem ersten Abgleich sichern: Beim Umstieg auf eine neue Version ist das der alte Stand.
        sicherungWennNoetig()
        await sync()
        alteLoeschvermerkeLeeren()
    }

    /// Einmalig: Löschvermerke aus älteren Versionen (noch mit Inhalt) leeren.
    private func alteLoeschvermerkeLeeren() {
        let merker = "v2.loeschvermerkeGeleert"
        guard !UserDefaults.standard.bool(forKey: merker), syncFehler == nil else { return }
        aendern(rueckgaengig: false, papierkorb: false) { $0.loeschvermerkeLeeren(vorher: nil, versatz: 1) }
        UserDefaults.standard.set(true, forKey: merker)
    }

    // MARK: Einrichtung

    /// Prüft, ob im Ordner schon eine Sync-Datei liegt (z. B. vom anderen Gerät).
    nonisolated static func hatSyncDatei(in ordner: URL) async -> Bool {
        await Task.detached {
            let ok = ordner.startAccessingSecurityScopedResource()
            defer { if ok { ordner.stopAccessingSecurityScopedResource() } }
            return (try? lesen(syncDatei(ordner))) != nil
        }.value
    }

    /// Eine Sync-Datei, die schon im persönlichen ByCS-Drive liegt (z. B. vom Mac).
    struct ServerFund: Identifiable, Hashable {
        /// Ordner im persönlichen Bereich, z. B. „00__Allgemein/SchulApp“.
        let ordner: String
        let geaendert: Date?
        var id: String { ordner }
    }

    /// Sucht vorhandene Sync-Dateien auf dem Server: „SchulApp“ ganz oben oder in einem der obersten Ordner.
    /// Die zuletzt geänderte steht vorn. Fehler (z. B. kein Internet) werden gemeldet, damit nie aus Versehen
    /// eine zweite Sync-Datei angelegt wird.
    static func aufServerSuchen() async throws -> [ServerFund] {
        let space = try await DriveAPI.persoenlich()
        let oben = try await DriveAPI.liste(space, "") ?? []
        var kandidaten = [serverOrdner]
        for o in oben where o.ordner && o.name != serverOrdner { kandidaten.append(o.name + "/" + serverOrdner) }
        var funde: [ServerFund] = []
        for k in kandidaten {
            guard let datei = try await DriveAPI.liste(space, k)?.first(where: { !$0.ordner && $0.name == dateiname }) else { continue }
            funde.append(ServerFund(ordner: k, geaendert: datei.geaendert))
        }
        return funde.sorted { ($0.geaendert ?? .distantPast) > ($1.geaendert ?? .distantPast) }
    }

    /// Richtet den Sync ein. Wirft einen Fehler, wenn das Passwort nicht zur vorhandenen Datei passt.
    func einrichten(ordner url: URL, passwort pw: String) async throws {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        let server = Self.istServer(url)
        let lesezeichen = server ? nil
            : try url.bookmarkData(options: Self.erstellOptionen, includingResourceValuesForKeys: nil, relativeTo: nil)

        let alterOrdner = ordner, altesPasswort = passwort, alterKey = key
        ordner = url
        passwort = pw
        key = nil   // neues Passwort oder neuer Ordner: Schlüssel neu ableiten

        await sync()
        if let fehler = syncFehler {
            ordner = alterOrdner; passwort = altesPasswort; key = alterKey
            throw NSError(domain: "SchulApp", code: 1, userInfo: [NSLocalizedDescriptionKey: fehler])
        }
        if server {
            UserDefaults.standard.set(url.absoluteString, forKey: Self.serverKey)
            UserDefaults.standard.removeObject(forKey: Self.bookmarkKey)
        } else {
            UserDefaults.standard.set(lesezeichen, forKey: Self.bookmarkKey)
            UserDefaults.standard.removeObject(forKey: Self.serverKey)
        }
        passwortMerken(pw)
        ordnerName = url.lastPathComponent
        zustand = .bereit
        lokalSpeichern()
        alteLoeschvermerkeLeeren()
    }

    /// Speichert das Sync-Passwort im Schlüsselbund und meldet es, wenn das nicht klappt.
    private func passwortMerken(_ pw: String) {
        guard !Keychain.set(pw, for: Self.passwortKey) else { return }
        syncFehler = "Das Sync-Passwort ließ sich nicht im Schlüsselbund speichern. Nach dem nächsten Start musst du es noch einmal eingeben."
    }

    /// Mindestlänge für neue Sync-Passwörter (die Datei liegt im ByCS-Drive und könnte offline angegriffen werden).
    nonisolated static let passwortMindestlaenge = 12

    /// Das aktuelle Sync-Passwort ist kürzer als heute verlangt (ältere Einrichtung).
    var passwortZuKurz: Bool { !passwort.isEmpty && passwort.count < Self.passwortMindestlaenge }

    /// Neues Sync-Passwort: Die Sync-Datei wird mit neuem Salz und Schlüssel komplett neu verschlüsselt.
    /// Andere Geräte können sie danach erst nach Eingabe des neuen Passworts wieder lesen.
    func passwortAendern(alt: String, neu pw: String) async throws {
        func fehler(_ t: String) -> NSError { NSError(domain: "SchulApp", code: 2, userInfo: [NSLocalizedDescriptionKey: t]) }
        guard let ordner else { throw fehler("Der Sync ist nicht eingerichtet.") }
        guard alt == passwort else { throw fehler("Das bisherige Sync-Passwort stimmt nicht.") }
        guard pw.count >= Self.passwortMindestlaenge else { throw fehler("Das neue Passwort braucht mindestens \(Self.passwortMindestlaenge) Zeichen.") }
        guard !syncLaeuft else { throw fehler("Gerade läuft ein Abgleich. Bitte gleich noch einmal versuchen.") }
        geplant?.cancel()
        // Erst den neuesten Stand holen, damit nichts vom anderen Gerät verloren geht.
        await sync()
        if let f = syncFehler { throw fehler(f) }
        syncLaeuft = true
        defer { syncLaeuft = false }
        let stand = doc
        let neuerKey = try await Task.detached { try SyncCrypto.newKey(password: pw) }.value
        let daten = try SyncCrypto.encrypt(try SyncDocument.encoder().encode(stand), with: neuerKey)
        var geschrieben = false
        if let z = try await fernZiel(ordner) {
            let url = DriveAPI.url(z.space, z.pfad)
            let (_, h) = try await DriveAPI.anfrage(url, methode: "HEAD", erlaubt: [404])
            // Am Standardort keine Datei: Dann lief der Abgleich über die Datei, also auch dorthin schreiben.
            if h.statusCode != 404 || z.sicher {
                var kopf = ["Content-Type": "application/octet-stream"]
                if h.statusCode != 404, let etag = h.value(forHTTPHeaderField: "ETag") { kopf["If-Match"] = etag }
                let (_, p) = try await DriveAPI.anfrage(url, methode: "PUT", header: kopf, body: daten, erlaubt: [412])
                if p.statusCode == 412 {
                    throw fehler("Die Sync-Datei wurde gerade auf einem anderen Gerät geändert. Bitte noch einmal versuchen.")
                }
                geschrieben = true
            }
        }
        if !geschrieben {
            try await Task.detached {
                let ok = ordner.startAccessingSecurityScopedResource()
                defer { if ok { ordner.stopAccessingSecurityScopedResource() } }
                let datei = Self.syncDatei(ordner)
                try Self.schreiben(daten, nach: datei, neu: false, atomar: !Self.istDatei(ordner))
            }.value
        }
        passwort = pw
        key = neuerKey
        passwortMerken(pw)
        lokalSpeichern()
        await sicherungenUmschluesseln(altesPasswort: alt, neuerKey: neuerKey)
        letzterSync = Date()
    }

    /// Zurück zur Einrichtung (anderer Ordner oder anderes Gerät). Die Daten bleiben erhalten.
    func neuEinrichten() {
        geplant?.cancel()
        zustand = .einrichten
    }

    // MARK: Ändern

    /// Ändert die Daten, speichert lokal und gleicht kurz danach mit dem ByCS-Drive ab.
    /// `rueckgaengig: false` für alles, was die App von selbst tut (Abgleich, Aufräumen).
    /// `papierkorb: false`, wenn Gelöschtes nicht aufgehoben werden soll.
    func aendern(_ name: String? = nil, rueckgaengig: Bool = true, papierkorb: Bool = true, _ f: (inout SyncDocument) -> Void) {
        let vorher = doc
        var neu = doc
        f(&neu)
        let u = Unterschied(vorher, neu)
        neu.papierkorbPflegen(papierkorb ? u : nil)
        // Datenschutz: Gelöschtes nicht mit Inhalt als Löschvermerk aufheben.
        neu.loeschvermerkeLeeren(vorher: vorher)
        doc = neu
        if rueckgaengig { merkeAktion(name, vorher: vorher, geloescht: papierkorb && u.geloeschtAnzahl > 0) }
        lokalSpeichern()
        geplant?.cancel()
        geplant = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.sync()
        }
    }

    // MARK: Rückgängig und Hinweise

    struct Hinweis: Equatable {
        let id = UUID()
        let text: String
        let mitRueckgaengig: Bool
    }
    @Published private(set) var aktionen: [RueckAktion] = []
    @Published private(set) var hinweis: Hinweis?
    var letzteAktion: RueckAktion? { aktionen.last }

    private func merkeAktion(_ name: String?, vorher: SyncDocument, geloescht: Bool) {
        let u = Unterschied(vorher, doc)
        // Nur Einstellungen geändert oder nur die Tafel (hat ein eigenes „Rückgängig“).
        guard !u.istLeer, u.listen != ["Tafelbild"] || geloescht else { return }
        // Laufendes Tippen (z. B. Zeugnistext) zu einer Aktion zusammenfassen.
        let text: Set<String> = ["Stundeneintrag", "Zeugnis"]
        if let l = aktionen.last, l.listen == u.listen, u.listen.count == 1, text.contains(u.listen[0]),
           Date().timeIntervalSince(l.zeit) < 60, l.neu.planungen.map(\.id) == u.neu.planungen.map(\.id),
           l.neu.zeugnisse.map(\.id) == u.neu.zeugnisse.map(\.id) {
            aktionen[aktionen.count - 1].neu = u.neu
            return
        }
        aktionen.append(RueckAktion(name: name ?? u.aktion, zeit: Date(), alt: u.alt, neu: u.neu, geloescht: geloescht, listen: u.listen))
        if aktionen.count > 20 { aktionen.removeFirst() }
        if geloescht { zeigeHinweis(name ?? u.aktion, mitRueckgaengig: true) }
    }

    func letzteAktionEntnehmen() -> RueckAktion? { aktionen.popLast() }
    func aktionenVergessen() { aktionen = [] }

    func zeigeHinweis(_ text: String, mitRueckgaengig: Bool = false) {
        let h = Hinweis(text: text, mitRueckgaengig: mitRueckgaengig)
        withAnimation { hinweis = h }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: mitRueckgaengig ? 6_000_000_000 : 2_500_000_000)
            if self?.hinweis?.id == h.id { withAnimation { self?.hinweis = nil } }
        }
    }

    // MARK: Sicherungen

    /// Sichert den jetzigen Stand verschlüsselt auf diesem Gerät.
    @discardableResult
    func sicherungAnlegen() -> Bool {
        if demo { return false }
        guard let key, let plain = try? SyncDocument.encoder().encode(doc),
              let enc = try? SyncCrypto.encrypt(plain, with: key) else { return false }
        do { try SicherungsOrdner.schreiben(enc); return true } catch { return false }
    }

    /// Beim Start und beim Öffnen: eine Sicherung, wenn die letzte älter als vier Stunden ist.
    func sicherungWennNoetig() {
        guard zustand == .bereit, !doc.klassen.isEmpty else { return }
        if let l = SicherungsOrdner.liste().first, Date().timeIntervalSince(l.zeit) < 4 * 3600 { return }
        sicherungAnlegen()
    }

    func sicherungLesen(_ s: Sicherung) async throws -> SyncDocument {
        let pw = passwort, k = key
        return try await Task.detached {
            let daten = try Data(contentsOf: s.url)
            let r = try SyncCrypto.decrypt(daten, password: pw, known: k)
            return try SyncDocument.decoder().decode(SyncDocument.self, from: r.plain)
        }.value
    }

    /// Nach einem neuen Sync-Passwort die Sicherungen neu verschlüsseln, damit sie lesbar bleiben.
    private func sicherungenUmschluesseln(altesPasswort: String, neuerKey: SyncCrypto.Key) async {
        await Task.detached {
            var bekannt: SyncCrypto.Key?
            for s in SicherungsOrdner.liste() {
                guard let daten = try? Data(contentsOf: s.url),
                      let r = try? SyncCrypto.decrypt(daten, password: altesPasswort, known: bekannt),
                      let neu = try? SyncCrypto.encrypt(r.plain, with: neuerKey) else { continue }
                bekannt = r.key
                #if os(iOS)
                try? neu.write(to: s.url, options: [.atomic, .completeFileProtection])
                #else
                try? neu.write(to: s.url, options: .atomic)
                #endif
            }
        }.value
    }

    func speichere<T: SyncRecord>(_ r: T, in pfad: WritableKeyPath<SyncDocument, [T]>, rueckgaengig: Bool = true) {
        var neu = r
        neu.geaendert = Date()
        aendern(rueckgaengig: rueckgaengig, papierkorb: rueckgaengig) { d in
            if let i = d[keyPath: pfad].firstIndex(where: { $0.id == neu.id }) { d[keyPath: pfad][i] = neu }
            else { d[keyPath: pfad].append(neu) }
        }
    }

    func loesche<T: SyncRecord>(_ r: T, in pfad: WritableKeyPath<SyncDocument, [T]>) {
        var weg = r
        weg.geloescht = true
        speichere(weg, in: pfad)
    }

    // MARK: Abgleich

    func sync() async {
        if demo { return }
        guard let ordner, !passwort.isEmpty, !syncLaeuft else { return }
        syncLaeuft = true
        defer { syncLaeuft = false }
        let pw = passwort, lokal = doc
        do {
            // Bevorzugt direkt mit dem ByCS-Drive-Server abgleichen: Die ByCS-Drive-App am iPad liefert
            // über die Dateien-App oft einen alten Zwischenstand (verschiedene Uhrzeiten auf iPad und Mac).
            var ergebnis: (SyncDocument, SyncCrypto.Key)?
            if let ziel = try await fernZiel(ordner) {
                ergebnis = try await syncFern(ziel, lokal: lokal, pw: pw)
            }
            if ergebnis == nil {
                let k = key
                ergebnis = try await Task.detached { () throws -> (SyncDocument, SyncCrypto.Key) in
                    let ok = ordner.startAccessingSecurityScopedResource()
                    defer { if ok { ordner.stopAccessingSecurityScopedResource() } }
                    let datei = Self.syncDatei(ordner)
                    Self.frischHolen(datei)
                    let alt = try Self.lesen(datei)
                    let (zusammen, schluessel, neu) = try Self.verarbeite(alt, lokal: lokal, pw: pw, key: k)
                    if let neu {
                        try Self.schreiben(neu, nach: datei, neu: alt == nil, atomar: !Self.istDatei(ordner))
                    }
                    return (zusammen, schluessel)
                }.value
            }
            guard let e = ergebnis else { return }
            let (zusammen, neuerKey) = e
            key = neuerKey
            // Während des Abgleichs Geändertes bleibt erhalten.
            let vorher = doc
            doc = SyncDocument.merge(zusammen, vorher)
            letzterSync = Date()
            syncFehler = nil
            lokalSpeichern()
            if doc != zusammen { aendern(rueckgaengig: false, papierkorb: false) { _ in } }
            await konfliktkopienPruefen()
        } catch let e as SyncCrypto.Failure {
            syncFehler = e.localizedDescription
        } catch let e as CocoaError where e.code == .fileWriteFileExists {
            syncFehler = "Auf einem anderen Gerät wurde gerade eine Sync-Datei angelegt. Bitte gleich noch einmal synchronisieren."
        } catch {
            syncFehler = "Abgleich mit dem ByCS-Drive fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    // MARK: Konfliktkopien

    /// Sucht Konfliktkopien neben der Sync-Datei und führt neue mit dem jetzigen Stand zusammen.
    /// Nur wo der Ordner auf dem Gerät liegt (Mac); das iPad bekommt das Ergebnis über den Abgleich.
    private func konfliktkopienPruefen(erzwingen: Konfliktkopie? = nil) async {
        guard let ordner, !Self.istServer(ordner), !doc.klassen.aktiv.isEmpty else { return }
        let gemerkt = Konfliktkopie.gemerkt, pw = passwort, k = key
        let gelesen = await Task.detached { () -> [(kopie: Konfliktkopie, inhalt: SyncDocument?)] in
            let ok = ordner.startAccessingSecurityScopedResource()
            defer { if ok { ordner.stopAccessingSecurityScopedResource() } }
            return Konfliktkopie.suchen(neben: Self.syncDatei(ordner)).map { fund in
                var f = fund
                if f.id != erzwingen?.id, let s = gemerkt[f.id] { f.status = s; return (f, nil) }
                guard let daten = try? Self.lesen(f.url),
                      let r = try? SyncCrypto.decrypt(daten, password: pw, known: k),
                      let d = try? SyncDocument.decoder().decode(SyncDocument.self, from: r.plain),
                      d.format == SyncDocument.currentFormat, d.version <= SyncDocument.aktuelleVersion else {
                    f.status = .unlesbar
                    return (f, nil)
                }
                return (f, d)
            }
        }.value

        // Ab hier ohne Unterbrechung, damit zwischendurch nichts geändert werden kann.
        var stand = doc, kopien: [Konfliktkopie] = []
        for g in gelesen {
            var f = g.kopie
            if let d = g.inhalt { (stand, f.status) = Konfliktkopie.einordnen(d, in: stand, erzwingen: f.id == erzwingen?.id) }
            kopien.append(f)
        }
        if stand != doc {
            // Ohne Sicherung nichts zusammenführen; beim nächsten Abgleich wird es erneut versucht.
            guard sicherungAnlegen() else { return }
            aendern(Konfliktkopie.aktion) { $0 = stand }
            zuletztZusammengefuehrt = Set(kopien.filter { $0.status == .zusammengefuehrt && gemerkt[$0.id] != .zusammengefuehrt }.map(\.id))
            zeigeHinweis(Konfliktkopie.aktion, mitRueckgaengig: true)
        }
        if konfliktkopien != kopien { konfliktkopien = kopien }
        let neu = Dictionary(kopien.map { ($0.id, $0.status) }, uniquingKeysWith: { a, _ in a })
        if neu != gemerkt { Konfliktkopie.gemerkt = neu }
    }

    private var zuletztZusammengefuehrt: Set<String> = []

    /// Nach „Rückgängig“ ist der Inhalt der Kopie nicht mehr übernommen: nicht als erledigt zum Löschen anbieten.
    func konfliktkopienZurueckgenommen() {
        for i in konfliktkopien.indices where zuletztZusammengefuehrt.contains(konfliktkopien[i].id) {
            konfliktkopien[i].status = .zurueckgenommen
        }
        Konfliktkopie.gemerkt = Dictionary(konfliktkopien.map { ($0.id, $0.status) }, uniquingKeysWith: { a, _ in a })
        zuletztZusammengefuehrt = []
    }

    func konfliktkopieErneut(_ k: Konfliktkopie) async {
        guard !syncLaeuft else { return }
        syncLaeuft = true
        await konfliktkopienPruefen(erzwingen: k)
        syncLaeuft = false
    }

    /// Löscht nur Kopien, deren Inhalt schon übernommen ist und die sich seitdem nicht geändert haben.
    func konfliktkopienLoeschen() async {
        guard let ordner, !syncLaeuft, syncFehler == nil else { return }
        let erledigt = Set(konfliktkopien.filter(\.status.erledigt).map(\.id))
        let weg = await Task.detached { () -> Set<String> in
            let ok = ordner.startAccessingSecurityScopedResource()
            defer { if ok { ordner.stopAccessingSecurityScopedResource() } }
            var weg: Set<String> = []
            for f in Konfliktkopie.suchen(neben: Self.syncDatei(ordner)) where erledigt.contains(f.id) {
                #if os(macOS)
                // Am Mac in den Papierkorb, dort lassen sie sich notfalls zurückholen.
                if (try? FileManager.default.trashItem(at: f.url, resultingItemURL: nil)) != nil { weg.insert(f.id) }
                #else
                if (try? FileManager.default.removeItem(at: f.url)) != nil { weg.insert(f.id) }
                #endif
            }
            return weg
        }.value
        konfliktkopien.removeAll { weg.contains($0.id) }
        if weg.count < erledigt.count { zeigeHinweis("Einige Kopien ließen sich nicht löschen") }
    }

    /// Entschlüsselt den Stand vom Server bzw. aus der Datei, führt ihn mit dem lokalen zusammen und
    /// liefert verschlüsselte Daten zum Zurückschreiben – nil, wenn sich nichts geändert hat.
    nonisolated static func verarbeite(_ daten: Data?, lokal: SyncDocument, pw: String,
                                       key k: SyncCrypto.Key?) throws -> (SyncDocument, SyncCrypto.Key, Data?) {
        var key = k
        var entfernt: SyncDocument?
        if let daten {
            let (plain, kk) = try SyncCrypto.decrypt(daten, password: pw, known: key)
            key = kk
            let d = try SyncDocument.decoder().decode(SyncDocument.self, from: plain)
            guard d.format == SyncDocument.currentFormat else { throw SyncCrypto.Failure.notASyncFile }
            // Neuere App auf einem anderen Gerät: nicht zurückschreiben, sonst gingen deren neue Daten verloren.
            guard d.version <= SyncDocument.aktuelleVersion else { throw SyncCrypto.Failure.unsupportedVersion }
            entfernt = d
        }
        let schluessel = try key ?? SyncCrypto.newKey(password: pw)
        let zusammen = entfernt.map { SyncDocument.merge($0, lokal) } ?? lokal
        guard entfernt != zusammen else { return (zusammen, schluessel, nil) }
        let plain = try SyncDocument.encoder().encode(zusammen)
        return (zusammen, schluessel, try SyncCrypto.encrypt(plain, with: schluessel))
    }

    // MARK: Direkt über den ByCS-Drive-Server

    /// Pfad der Sync-Datei im persönlichen Bereich, abgeleitet aus dem gewählten Ort
    /// (z. B. …/bycsdrive/Persönlich/00__Allgemein/SchulApp/SchulApp.sync).
    nonisolated static func drivePfad(_ ort: URL) -> String? {
        let teile = syncDatei(ort).pathComponents.map { $0.precomposedStringWithCanonicalMapping }
        if istServer(ort) { return teile.dropFirst(2).joined(separator: "/") }   // „/“ und „Persönlich“
        guard let i = teile.lastIndex(where: { $0 == "Persönlich" || $0 == "Personal" }), i + 1 < teile.count else { return nil }
        return teile[(i + 1)...].joined(separator: "/")
    }
    /// Falls der Ort am iPad nicht verrät, wo die Datei auf dem Server liegt: der übliche Ablageort.
    private static let standardPfad = "00__Allgemein/SchulApp/" + dateiname

    private var driveGewartet = false

    /// Server-Ziel, wenn die Drive-Anmeldung in der App besteht; sonst nil (dann über die Datei).
    /// Liegt der Ort nur auf dem Server, gibt es keine Datei als Ausweg: Dann wird der Fehler gemeldet.
    private func fernZiel(_ ort: URL) async throws -> (space: DriveSpace, pfad: String, sicher: Bool)? {
        let b = DriveBrowser.shared
        b.ladeStart()
        var t = await b.token()
        if t == nil && !driveGewartet {
            // Beim ersten Abgleich nach dem Start kurz warten, bis die Drive-Seite angemeldet ist.
            driveGewartet = true
            for _ in 0..<10 where t == nil {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                t = await b.token()
            }
        }
        let nurServer = Self.istServer(ort)
        guard t != nil else {
            if nurServer { throw DriveFehler.nichtAngemeldet }
            return nil
        }
        let s: DriveSpace
        do { s = try await DriveAPI.persoenlich() } catch {
            if nurServer { throw error }
            return nil
        }
        if let p = Self.drivePfad(ort) { return (s, p, true) }
        return (s, Self.standardPfad, false)
    }

    /// Abgleich über WebDAV mit ETag: Wurde die Datei zwischen Lesen und Schreiben woanders geändert,
    /// wird neu gelesen und erneut zusammengeführt. nil = Datei am Standardort nicht vorhanden.
    private func syncFern(_ z: (space: DriveSpace, pfad: String, sicher: Bool), lokal: SyncDocument,
                          pw: String) async throws -> (SyncDocument, SyncCrypto.Key)? {
        let url = DriveAPI.url(z.space, z.pfad)
        for _ in 0..<3 {
            let (d, h) = try await DriveAPI.anfrage(url, erlaubt: [404])
            if h.statusCode == 404 && !z.sicher { return nil }
            let alt: Data? = h.statusCode == 404 ? nil : d
            let etag = h.value(forHTTPHeaderField: "ETag")
            let k = key
            let (zusammen, schluessel, neu) = try await Task.detached {
                try Self.verarbeite(alt, lokal: lokal, pw: pw, key: k)
            }.value
            guard let neu else { return (zusammen, schluessel) }
            // Erste Einrichtung am iPad: Den Ordner legt die App selbst an.
            if alt == nil, let ordner, Self.istServer(ordner) {
                try await DriveAPI.ordnerAnlegen(z.space, z.pfad.split(separator: "/").dropLast().joined(separator: "/"))
            }
            var kopf = ["Content-Type": "application/octet-stream"]
            if let etag { kopf["If-Match"] = etag } else { kopf["If-None-Match"] = "*" }
            let (_, p) = try await DriveAPI.anfrage(url, methode: "PUT", header: kopf, body: neu, erlaubt: [412])
            if p.statusCode != 412 { return (zusammen, schluessel) }
        }
        throw DriveFehler.http(412, "Die Sync-Datei wurde gerade auf einem anderen Gerät geändert. Bitte gleich noch einmal abgleichen.")
    }

    // MARK: Dateien

    /// Liegt die Sync-Datei bei einem Dateianbieter (ByCS-Drive-App am iPad), hält das System oft eine
    /// zwischengespeicherte Kopie und liefert beim Lesen einen alten Stand: Änderungen vom anderen Gerät
    /// fehlen dann und werden beim Zurückschreiben sogar überschrieben. Darum die lokale Kopie vor dem Lesen
    /// verwerfen, damit der Anbieter den aktuellen Stand vom Server holt. Noch nicht hochgeladene Dateien
    /// bleiben unangetastet; normale Ordner (z. B. Nextcloud-Ordner am Mac) sind nicht betroffen.
    nonisolated static func frischHolen(_ url: URL) {
        guard let w = try? url.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemIsUploadedKey,
                                                        .ubiquitousItemIsUploadingKey]),
              w.isUbiquitousItem == true,
              w.ubiquitousItemIsUploaded != false, w.ubiquitousItemIsUploading != true else { return }
        try? FileManager.default.evictUbiquitousItem(at: url)
        try? FileManager.default.startDownloadingUbiquitousItem(at: url)
    }

    nonisolated static func lesen(_ url: URL) throws -> Data? {
        var fehler: NSError?
        var ergebnis: Result<Data?, Error> = .success(nil)
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &fehler) { u in
            if FileManager.default.fileExists(atPath: u.path) {
                ergebnis = Result { Optional(try Data(contentsOf: u)) }
            }
        }
        if let fehler { throw fehler }
        return try ergebnis.get()
    }

    /// Schreibt die Datei. Ist sie neu, wird nie eine (vielleicht noch nicht geladene) Datei überschrieben.
    /// Ist nur die Datei selbst freigegeben (nicht ihr Ordner), wird direkt hineingeschrieben,
    /// weil atomares Schreiben eine Hilfsdatei im Ordner bräuchte.
    nonisolated static func schreiben(_ daten: Data, nach url: URL, neu: Bool, atomar: Bool = true) throws {
        var fehler: NSError?
        var schreibFehler: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: neu || !atomar ? [] : .forReplacing, error: &fehler) { u in
            let optionen: Data.WritingOptions = neu ? [.withoutOverwriting] : (atomar ? [.atomic] : [])
            do { try daten.write(to: u, options: optionen) } catch { schreibFehler = error }
        }
        if let e = fehler ?? schreibFehler { throw e }
    }

    private static var lokaleDatei: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SchulAppV2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("lokal.sync")
    }

    private func lokalSpeichern() {
        if demo { return }
        guard let key, let plain = try? SyncDocument.encoder().encode(doc),
              let enc = try? SyncCrypto.encrypt(plain, with: key) else { return }
        #if os(iOS)
        // Dateischutz „Complete“: nur lesbar, solange das iPad entsperrt ist.
        try? enc.write(to: Self.lokaleDatei, options: [.atomic, .completeFileProtection])
        #else
        try? enc.write(to: Self.lokaleDatei, options: .atomic)
        #endif
    }

    private func lokalLaden() async {
        let pw = passwort
        guard let daten = try? Data(contentsOf: Self.lokaleDatei) else { return }
        let r = await Task.detached { () -> (SyncDocument, SyncCrypto.Key)? in
            guard let r = try? SyncCrypto.decrypt(daten, password: pw, known: nil),
                  let d = try? SyncDocument.decoder().decode(SyncDocument.self, from: r.plain) else { return nil }
            return (d, r.key)
        }.value
        if let r { doc = r.0; key = r.1 }
    }

    // MARK: Lesezeichen

    #if os(macOS)
    private static let erstellOptionen: URL.BookmarkCreationOptions = [.withSecurityScope]
    private static let aufloeseOptionen: URL.BookmarkResolutionOptions = [.withSecurityScope]
    #else
    private static let erstellOptionen: URL.BookmarkCreationOptions = []
    private static let aufloeseOptionen: URL.BookmarkResolutionOptions = []
    #endif

    private static func ordnerAusLesezeichen() -> URL? {
        if let s = UserDefaults.standard.string(forKey: serverKey), let url = URL(string: s) { return url }
        guard let daten = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var veraltet = false
        guard let url = try? URL(resolvingBookmarkData: daten, options: aufloeseOptionen,
                                 relativeTo: nil, bookmarkDataIsStale: &veraltet) else { return nil }
        if veraltet {
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            if let neu = try? url.bookmarkData(options: erstellOptionen, includingResourceValuesForKeys: nil, relativeTo: nil) {
                UserDefaults.standard.set(neu, forKey: bookmarkKey)
            }
        }
        return url
    }
}
