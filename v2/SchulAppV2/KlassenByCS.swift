import SwiftUI

// Klassen über ByCS (Wunsch Manu 15.12.2026):
// - Die Klassenleitung legt eine Klasse im ByCS-Drive an: Space „Klasse 7a“ nur für Lehrkräfte mit `klasse.json`
//   (Klassenname, Fächer, Schülerliste nur mit Namen und Fächerwahl, eingeladene Lehrkräfte) und Space
//   „Hausaufgaben 7a“ für die Schüler-App (siehe KlassenOrdner.swift).
// - Eingeladene Lehrkräfte übernehmen Klasse und Schülerliste automatisch (gleiche Schüler-IDs) und sehen die
//   Hausaufgaben und Probentermine aller Lehrkräfte der Klasse.
// - Notenlisten (Entscheidung Manu: sieht NUR die Klassenleitung): Die Fachlehrkraft legt die Datei in ihr eigenes
//   ByCS-Drive (Ordner „SchulApp-Notenlisten“) und gibt sie nur der Klassenleitung frei. Die App der Klassenleitung
//   liest „Mit mir geteilt“ und übernimmt die Noten (markiert mit `von`).
// Förderbedarf, Adressen, Medikamente usw. verlassen die verschlüsselte Sync-Datei nie.

/// Inhalt von `klasse.json` im Space „Klasse …“.
struct KlassenInfo: Codable, Equatable {
    static let typWert = "SchulApp-JPW-Klasse"
    static let datei = "klasse.json"
    static let spacePraefix = "Klasse "

    struct Kind: Codable, Equatable {
        var id: UUID
        var vorname: String
        var nachname: String
        var faecherWahl: [String: String]?
        /// ByCS-Konto-ID des Kindes (falls bekannt, z. B. für Schüler-Spaces).
        var bycs: String?
    }

    var typ = KlassenInfo.typWert
    var version = 1
    var id: UUID
    var name: String
    var faecher: [String]
    var klassenleitung: String
    var klassenleitungKonto: String?
    var schueler: [Kind]
    var lehrkraefte: [KlassenLehrkraft]
    var stand: String

    static func spaceName(_ klasse: String) -> String { spacePraefix + klasse.trimmingCharacters(in: .whitespaces) }

    static func klasse(ausSpace name: String) -> String? {
        guard name.hasPrefix(spacePraefix), !name.contains(DriveSpace.trenner) else { return nil }
        let k = name.dropFirst(spacePraefix.count).trimmingCharacters(in: .whitespaces)
        return k.isEmpty ? nil : k
    }
}

/// Notenliste einer Fachlehrkraft für die Klassenleitung.
struct Notenliste: Codable {
    static let typWert = "SchulApp-JPW-Notenliste"
    static let ordner = "SchulApp-Notenlisten"

    var typ = Notenliste.typWert
    var version = 1
    /// ID der Klasse bei der Klassenleitung.
    var klasse: UUID
    var klassenName: String
    var fach: String
    var lehrkraft: String
    var stand: String
    var probenGewicht: Int
    var nachweise: [Leistungsnachweis]
    var noten: [Note]
    /// Schüler-ID → „Nachname, Vorname“ (falls die IDs nicht übereinstimmen).
    var namen: [String: String]
}

@MainActor
final class KlassenByCS: ObservableObject {
    static let shared = KlassenByCS()

    /// Spaces „Klasse …“ (Klassenname → Space).
    @Published private(set) var lehrerSpaces: [String: DriveSpace] = [:]
    /// Dateien der anderen Lehrkräfte im Space „Hausaufgaben …“ (Klassenname → Dateien).
    @Published private(set) var fremde: [String: [Klassenfeed]] = [:]
    @Published private(set) var laeuft = false
    @Published private(set) var meldung: String?
    @Published private(set) var letzterAbgleich: Date?
    private var ich: (id: String, name: String)?

    // MARK: Konto

    func meinKonto() async throws -> (id: String, name: String) {
        if let ich { return ich }
        let (j, _) = try await DriveAPI.json("/graph/v1.0/me")
        guard let id = j["id"] as? String else { throw DriveFehler.nichtAngemeldet }
        let i = (id, j["displayName"] as? String ?? "")
        ich = i
        return i
    }

    func spacesLaden() async throws {
        var neu: [String: DriveSpace] = [:]
        for s in try await DriveAPI.spaces() {
            if let k = KlassenInfo.klasse(ausSpace: s.name) { neu[k] = s }
        }
        lehrerSpaces = neu
        try await KlassenOrdner.shared.spacesLaden(erzwingen: true)
    }

    // MARK: Klassenleitung

    /// Legt beide Spaces an (falls nötig) und schreibt `klasse.json`. Die Klasse wird als eigene Klassenleitung markiert.
    func anlegen(_ k: Klasse, store: SyncStore) async throws {
        laeuft = true
        defer { laeuft = false }
        DriveBrowser.shared.ladeStart()
        try await spacesLaden()
        let name = k.name.trimmingCharacters(in: .whitespaces)
        if lehrerSpaces[name] == nil { _ = try await DriveAPI.spaceAnlegen(KlassenInfo.spaceName(name)) }
        if KlassenOrdner.shared.spaces[name] == nil { _ = try await DriveAPI.spaceAnlegen(KlassenOrdner.spaceName(name)) }
        var n = k
        n.klassenleitung = true
        store.speichere(n, in: \.klassen)
        if store.doc.einstellungen.schuelerApp == nil {
            store.aendern { d in d.einstellungen.schuelerApp = .neu(); d.einstellungen.geaendert = Date() }
        }
        try await spacesLaden()
        try await klasseSchreiben(n)
    }

    /// Schreibt `klasse.json` (nur bei eigener Klassenleitung und vorhandenem Space).
    func klasseSchreiben(_ k: Klasse) async throws {
        guard k.klassenleitung == true, k.quelle == nil,
              let space = lehrerSpaces[k.name.trimmingCharacters(in: .whitespaces)] else { return }
        let ich = try await meinKonto()
        let info = KlassenInfo(id: k.id, name: k.name, faecher: k.faecher, klassenleitung: ich.name, klassenleitungKonto: ich.id,
                               schueler: k.schuelerSortiert.map { .init(id: $0.id, vorname: $0.vorname, nachname: $0.nachname,
                                                                        faecherWahl: $0.faecherWahl, bycs: $0.bycs) },
                               lehrkraefte: k.lehrkraefte ?? [], stand: ISO8601DateFormatter().string(from: Date()))
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        _ = try await DriveAPI.speichern(space, KlassenInfo.datei, try e.encode(info), typ: "application/json")
    }

    /// Lädt eine Lehrkraft in beide Spaces ein (Bearbeiten) und trägt sie mit ihren Fächern in die Klasse ein.
    func einladen(_ p: DrivePerson, faecher: [String], in k: Klasse, store: SyncStore) async throws {
        laeuft = true
        defer { laeuft = false }
        try await spacesLaden()
        let name = k.name.trimmingCharacters(in: .whitespaces)
        guard let ls = lehrerSpaces[name] else { throw DriveFehler.http(404, "Klasse ist noch nicht im ByCS-Drive angelegt.") }
        try await DriveAPI.freigeben(drive: ls.id, nutzer: p.id)
        if let hs = KlassenOrdner.shared.spaces[name] { try await DriveAPI.freigeben(drive: hs.id, nutzer: p.id) }
        var n = k
        var l = n.lehrkraefte ?? []
        l.removeAll { $0.id == p.id }
        l.append(KlassenLehrkraft(id: p.id, name: p.name, faecher: faecher))
        n.lehrkraefte = l.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        store.speichere(n, in: \.klassen)
        try await klasseSchreiben(n)
    }

    /// Fächer einer eingeladenen Lehrkraft ändern (ohne neue Einladung).
    func faecherAendern(_ lk: KlassenLehrkraft, in k: Klasse, store: SyncStore) async {
        var n = k
        n.lehrkraefte = (n.lehrkraefte ?? []).map { $0.id == lk.id ? lk : $0 }
        store.speichere(n, in: \.klassen)
        try? await klasseSchreiben(n)
    }

    private var geplant: Task<Void, Never>?

    /// Nach Änderungen an Klassen: eigene `klasse.json` in 5 Sekunden neu schreiben.
    func planen(_ store: SyncStore) {
        guard !lehrerSpaces.isEmpty else { return }
        geplant?.cancel()
        geplant = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled, let self else { return }
            for k in store.doc.klassen.aktiv where k.klassenleitung == true && k.quelle == nil {
                try? await self.klasseSchreiben(k)
            }
        }
    }

    // MARK: Abgleich (alle Lehrkräfte)

    /// Übernimmt Klassen, in die man eingeladen wurde, schreibt eigene `klasse.json`, liest die Hausaufgaben der anderen
    /// Lehrkräfte und (als Klassenleitung) eingegangene Notenlisten.
    func abgleichen(_ store: SyncStore) async {
        guard !laeuft else { return }
        laeuft = true
        defer { laeuft = false }
        DriveBrowser.shared.ladeStart()
        do {
            try await spacesLaden()
            let ich = try await meinKonto()
            var neueKlassen = 0
            for (name, space) in lehrerSpaces {
                guard let d = try? await DriveAPI.laden(space, KlassenInfo.datei),
                      let info = try? JSONDecoder().decode(KlassenInfo.self, from: d), info.typ == KlassenInfo.typWert else { continue }
                if let eigene = store.doc.klassen.aktiv.first(where: { $0.id == info.id }), eigene.quelle == nil {
                    // Eigene Klasse (Klassenleitung): Stand im Drive aktuell halten.
                    try? await klasseSchreiben(eigene)
                    continue
                }
                if uebernehmen(info, ich: ich, name: name, store: store) { neueKlassen += 1 }
            }
            // Eingeladene Fachlehrkraft: ohne diese Einstellung würden ihre Hausaufgaben nie in den Klassenordner
            // „Hausaufgaben …“ geschrieben (Schalter unter Sync → Schüler-App war bisher von Hand einzuschalten).
            if store.doc.einstellungen.schuelerApp == nil, store.doc.klassen.aktiv.contains(where: { $0.quelle != nil }) {
                store.aendern { d in d.einstellungen.schuelerApp = .neu(); d.einstellungen.geaendert = Date() }
            }
            fremde = try await fremdeLesen(store)
            let noten = try await notenlistenEmpfangen(store)
            letzterAbgleich = Date()
            var t: [String] = []
            if neueKlassen > 0 { t.append("\(neueKlassen) Klasse(n) aus ByCS übernommen") }
            if noten > 0 { t.append("\(noten) Notenliste(n) eingegangen") }
            meldung = t.isEmpty ? nil : t.joined(separator: ", ")
        } catch {
            meldung = error.localizedDescription
        }
    }

    /// Klasse aus `klasse.json` übernehmen oder aktualisieren; true bei neuer Klasse.
    @discardableResult
    private func uebernehmen(_ info: KlassenInfo, ich: (id: String, name: String), name: String, store: SyncStore) -> Bool {
        let meineFaecher = info.lehrkraefte.first { $0.id == ich.id }?.faecher ?? []
        let vorhanden = store.doc.klassen.aktiv.first { $0.quelle == info.id || $0.id == info.id }
            ?? store.doc.klassen.aktiv.first { $0.quelle == nil && $0.klassenleitung != true
                && $0.name.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare(name) == .orderedSame }
        var k = vorhanden ?? Klasse(id: info.id, name: info.name)
        let neu = vorhanden == nil
        k.quelle = info.id
        k.klassenleitung = false
        k.klassenleitungName = info.klassenleitung
        k.klassenleitungKonto = info.klassenleitungKonto
        if neu || k.faecher.isEmpty { k.faecher = meineFaecher.isEmpty ? info.faecher : meineFaecher }
        // Schüler zusammenführen: gleiche ID oder gleicher Name → Namen/Fächerwahl aktualisieren, sonst ergänzen.
        var liste = k.schueler ?? []
        for kind in info.schueler {
            if let i = liste.firstIndex(where: { $0.id == kind.id })
                ?? liste.firstIndex(where: { $0.vorname == kind.vorname && $0.nachname == kind.nachname }) {
                liste[i].vorname = kind.vorname
                liste[i].nachname = kind.nachname
                if let w = kind.faecherWahl { liste[i].faecherWahl = w }
                if let b = kind.bycs { liste[i].bycs = b }
            } else {
                liste.append(Schueler(id: kind.id, vorname: kind.vorname, nachname: kind.nachname, faecherWahl: kind.faecherWahl,
                                      bycs: kind.bycs))
            }
        }
        k.schueler = liste
        if neu || k != vorhanden { store.speichere(k, in: \.klassen) }
        return neu
    }

    /// Dateien der anderen Lehrkräfte aus den Spaces „Hausaufgaben …“.
    private func fremdeLesen(_ store: SyncStore) async throws -> [String: [Klassenfeed]] {
        let eigene = (store.doc.einstellungen.schuelerApp?.kennung ?? "-") + Klassenfeed.dateiEndung
        var r: [String: [Klassenfeed]] = [:]
        for (name, space) in KlassenOrdner.shared.spaces {
            guard store.klassen.contains(where: { $0.name.trimmingCharacters(in: .whitespaces) == name }),
                  let liste = try? await DriveAPI.liste(space, "") else { continue }
            for e in liste where !e.ordner && e.name.hasSuffix(Klassenfeed.dateiEndung) && e.name != eigene {
                if let d = try? await DriveAPI.laden(space, e.name), let f = Klassenfeed.lesen(d) { r[name, default: []].append(f) }
            }
        }
        return r
    }

    /// Hausaufgaben anderer Lehrkräfte einer Klasse (nur Anzeige).
    func fremdeHausaufgaben(_ k: Klasse) -> [(feed: Klassenfeed, ha: Klassenfeed.Hausaufgabe)] {
        (fremde[k.name.trimmingCharacters(in: .whitespaces)] ?? [])
            .flatMap { f in f.hausaufgaben.map { (f, $0) } }
            .sorted { $0.ha.faellig > $1.ha.faellig }
    }

    /// Probentermine anderer Lehrkräfte (ohne die Klassenarbeiten aus dem Schulmanager, die jede Lehrkraft schon hat).
    func fremdeProben(_ k: Klasse) -> [(feed: Klassenfeed, probe: Klassenfeed.Probe)] {
        (fremde[k.name.trimmingCharacters(in: .whitespaces)] ?? [])
            .flatMap { f in f.proben.filter { !$0.id.hasPrefix("sm-") }.map { (f, $0) } }
            .sorted { $0.probe.datum < $1.probe.datum }
    }

    /// Neuester Klassenstundenplan, den eine andere Lehrkraft für diese Klasse ins Schülerheft schickt.
    func fremderStundenplan(_ k: Klasse) -> (feed: Klassenfeed, plan: Klassenfeed.Stundenplan)? {
        (fremde[k.name.trimmingCharacters(in: .whitespaces)] ?? [])
            .compactMap { f in f.stundenplan.map { (feed: f, plan: $0) } }
            .max { ($0.plan.standDatum ?? .distantPast) < ($1.plan.standDatum ?? .distantPast) }
    }

    // MARK: Notenlisten

    /// Fachlehrkraft: Notenliste eines Fachs in das eigene ByCS-Drive legen und nur der Klassenleitung freigeben.
    func notenlisteSenden(_ k: Klasse, fach: String, store: SyncStore) async throws {
        guard let kl = k.klassenleitungKonto else {
            throw DriveFehler.http(0, "Für \(k.name) ist keine Klassenleitung aus ByCS bekannt.")
        }
        laeuft = true
        defer { laeuft = false }
        let ich = try await meinKonto()
        let t = NotenTabelle(store: store, klasse: k, fach: fach)
        let ids = Set(t.schueler.map(\.id))
        let noten = store.doc.noten.aktiv.filter { $0.klasse == k.id && $0.fach == fach && ids.contains($0.schueler) && $0.von == nil }
        let liste = Notenliste(klasse: k.byCSID, klassenName: k.name, fach: fach,
                               lehrkraft: store.doc.einstellungen.schuelerApp?.name.isEmpty == false
                                   ? store.doc.einstellungen.schuelerApp!.name : ich.name,
                               stand: ISO8601DateFormatter().string(from: Date()),
                               probenGewicht: t.probe, nachweise: t.nachweise.filter { $0.von == nil }, noten: noten,
                               namen: Dictionary(uniqueKeysWithValues: t.schueler.map { ($0.id.uuidString, $0.name) }))
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        let daten = try e.encode(liste)
        let persoenlich = try await DriveAPI.persoenlich()
        try await DriveAPI.ordnerAnlegen(persoenlich, Notenliste.ordner)
        let datei = "\(Notenliste.ordner)/Noten \(Austeilen.sauber(k.name)) \(Austeilen.sauber(fach)).json"
        let (_, h) = try await DriveAPI.anfrage(DriveAPI.url(persoenlich, datei), methode: "PUT",
                                                header: ["Content-Type": "application/json"], body: daten)
        guard let fileID = h.value(forHTTPHeaderField: "OC-FileId") else {
            throw DriveFehler.http(0, "Datei gespeichert, aber ohne Kennung – Freigabe nicht möglich.")
        }
        try await DriveAPI.dateiFreigebenLesend(drive: persoenlich.id, item: fileID, nutzer: kl)
    }

    /// Klassenleitung: freigegebene Notenlisten lesen und als Noten übernehmen; gibt die Zahl geänderter Listen zurück.
    func notenlistenEmpfangen(_ store: SyncStore) async throws -> Int {
        let eigene = store.doc.klassen.aktiv.filter { $0.klassenleitung == true && $0.quelle == nil }
        guard !eigene.isEmpty else { return 0 }
        let (j, _) = try await DriveAPI.json("/graph/v1beta1/me/drive/sharedWithMe", erlaubt: [404])
        var geaendert = 0
        for w in j["value"] as? [[String: Any]] ?? [] {
            let remote = w["remoteItem"] as? [String: Any] ?? [:]
            let name = (w["name"] as? String) ?? (remote["name"] as? String) ?? ""
            guard name.hasSuffix(".json"), name.hasPrefix("Noten ") else { continue }
            var kandidaten: [URL] = []
            for q in [w, remote] {
                if let u = q["webDavUrl"] as? String, let url = URL(string: u) { kandidaten.append(url) }
            }
            if let id = remote["id"] as? String ?? w["id"] as? String,
               let u = URL(string: DriveAPI.basis + "/dav/spaces/" + (id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id)) {
                kandidaten.append(u)
            }
            var liste: Notenliste?
            for u in kandidaten {
                if let r = try? await DriveAPI.anfrage(u, erlaubt: [404]), r.1.statusCode == 200,
                   let l = try? JSONDecoder().decode(Notenliste.self, from: r.0), l.typ == Notenliste.typWert {
                    liste = l
                    break
                }
            }
            guard let l = liste, let k = eigene.first(where: { $0.id == l.klasse }) else { continue }
            if importieren(l, in: k, store: store) { geaendert += 1 }
        }
        return geaendert
    }

    /// Übernimmt eine Notenliste (gleiche IDs → erneutes Senden ersetzt die alte Fassung). true bei Änderungen.
    private func importieren(_ l: Notenliste, in k: Klasse, store: SyncStore) -> Bool {
        let kinder = k.schueler ?? []
        func kind(_ id: UUID) -> UUID? {
            if kinder.contains(where: { $0.id == id }) { return id }
            guard let n = l.namen[id.uuidString] else { return nil }
            return kinder.first { $0.name == n }?.id
        }
        var aenderung = false
        store.aendern { d in
            // Alte Fassung dieser Lehrkraft und dieses Fachs entfernen, dann neue eintragen.
            let neueNW = Set(l.nachweise.map(\.id)), neueN = Set(l.noten.map(\.id))
            for i in d.nachweise.indices where d.nachweise[i].klasse == k.id && d.nachweise[i].fach == l.fach
                && d.nachweise[i].von == l.lehrkraft && !neueNW.contains(d.nachweise[i].id) && !d.nachweise[i].geloescht {
                d.nachweise[i].geloescht = true; d.nachweise[i].geaendert = Date(); aenderung = true
            }
            for i in d.noten.indices where d.noten[i].klasse == k.id && d.noten[i].fach == l.fach
                && d.noten[i].von == l.lehrkraft && !neueN.contains(d.noten[i].id) && !d.noten[i].geloescht {
                d.noten[i].geloescht = true; d.noten[i].geaendert = Date(); aenderung = true
            }
            for var nw in l.nachweise {
                nw.klasse = k.id
                nw.von = l.lehrkraft
                if let i = d.nachweise.firstIndex(where: { $0.id == nw.id }) {
                    var alt = d.nachweise[i]; alt.geaendert = nw.geaendert
                    if alt != nw { d.nachweise[i] = nw; aenderung = true }
                } else { d.nachweise.append(nw); aenderung = true }
            }
            for var n in l.noten {
                guard let s = kind(n.schueler) else { continue }
                n.klasse = k.id
                n.schueler = s
                n.von = l.lehrkraft
                if let i = d.noten.firstIndex(where: { $0.id == n.id }) {
                    var alt = d.noten[i]; alt.geaendert = n.geaendert
                    if alt != n { d.noten[i] = n; aenderung = true }
                } else { d.noten.append(n); aenderung = true }
            }
            var g = d.einstellungen.probenGewichtJe ?? [:]
            let schluessel = k.id.uuidString + "|" + l.fach
            if g[schluessel] != l.probenGewicht {
                g[schluessel] = l.probenGewicht
                d.einstellungen.probenGewichtJe = g
                d.einstellungen.geaendert = Date()
            }
        }
        return aenderung
    }
}

extension DriveAPI {
    /// Rollen-ID „Kann anzeigen“ für Dateien (oCIS).
    private static let dateiLesenRollen = ["b1e2218d-eef8-4d4c-b82d-0f1a1b48f3b5"]

    /// Gibt eine einzelne Datei nur zum Lesen für eine Person frei.
    static func dateiFreigebenLesend(drive: String, item: String, nutzer: String) async throws {
        let i = item.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? item
        let (jetzt, _) = try await json("/graph/v1beta1/drives/\(drive)/items/\(i)/permissions", erlaubt: [404])
        let vorhanden = (jetzt["value"] as? [[String: Any]] ?? []).contains { p in
            ((p["grantedToV2"] as? [String: Any])?["user"] as? [String: Any])?["id"] as? String == nutzer
        }
        if vorhanden { return }
        let erlaubt = jetzt["@libre.graph.permissions.roles.allowedValues"] as? [[String: Any]] ?? []
        var kandidaten = dateiLesenRollen
        for r in erlaubt {
            let text = (r["displayName"] as? String ?? "") + " " + (r["description"] as? String ?? "")
            if text.range(of: "view|anzeig|lesen|betracht", options: [.regularExpression, .caseInsensitive]) != nil,
               text.range(of: "edit|bearbeit|manag|verwalt|upload", options: [.regularExpression, .caseInsensitive]) == nil,
               let id = r["id"] as? String { kandidaten.append(id) }
        }
        var grund = "keine passende Rolle"
        var gesehen = Set<String>()
        for rolle in kandidaten where gesehen.insert(rolle).inserted {
            let body: [String: Any] = ["recipients": [["objectId": nutzer, "@libre.graph.recipient.type": "user"]], "roles": [rolle]]
            let (j, code) = try await json("/graph/v1beta1/drives/\(drive)/items/\(i)/invite", methode: "POST", body: body,
                                           erlaubt: [400, 403, 409])
            if (200..<300).contains(code) || code == 409 { return }
            grund = "\(code) " + (((j["error"] as? [String: Any])?["message"] as? String) ?? "")
        }
        throw DriveFehler.http(0, "Freigabe an die Klassenleitung abgelehnt: " + grund)
    }
}

// MARK: - Oberfläche: Klasse im ByCS-Drive

struct KlasseByCSView: View {
    let klasseID: UUID
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @ObservedObject private var byCS = KlassenByCS.shared
    @ObservedObject private var ordner = KlassenOrdner.shared
    @Environment(\.dismiss) private var dismiss
    @State private var fehler: String?
    @State private var suche = ""
    @State private var treffer: [DrivePerson] = []
    @State private var neueFaecher: [String] = []
    @State private var gewaehlt: DrivePerson?
    @State private var schuelerEinladen: Klasse?

    private var k: Klasse? { store.klasse(klasseID) }
    private var name: String { (k?.name ?? "").trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                if let k {
                    if k.quelle != nil {
                        Section {
                            LabeledContent("Klassenleitung", value: k.klassenleitungName ?? "–")
                            LabeledContent("Meine Fächer", value: k.faecher.isEmpty ? "–" : k.faecher.joined(separator: ", "))
                            Text("Klasse und Schülerliste kommen von der Klassenleitung und werden automatisch aktualisiert. Deine Hausaufgaben gehen in den Ordner „Hausaufgaben \(name)“, Notenlisten schickst du unter Noten → „Mehr“ an die Klassenleitung.")
                                .font(.callout).foregroundStyle(.secondary)
                        } header: { Text("Aus ByCS übernommen") }
                    } else {
                        klassenleitung(k)
                    }
                }
                if let f = fehler ?? byCS.meldung {
                    Section { Text(f).font(.callout).foregroundStyle(fehler != nil ? Color.red : Color.secondary) }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("\(name) im ByCS-Drive")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
                if byCS.laeuft { ToolbarItem { ProgressView().controlSize(.small) } }
            }
            .task {
                DriveBrowser.shared.ladeStart()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                do { try await byCS.spacesLaden() } catch { fehler = error.localizedDescription }
            }
            .task(id: suche) { await suchen() }
            .sheet(item: $schuelerEinladen) { KlassenOrdnerEinrichten(klasse: $0) }
        }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 620)
        #endif
    }

    @ViewBuilder private func klassenleitung(_ k: Klasse) -> some View {
        let angelegt = byCS.lehrerSpaces[name] != nil
        Section {
            LabeledContent("Space für Lehrkräfte", value: angelegt ? "„Klasse \(name)“ ✓" : "noch nicht angelegt")
            LabeledContent("Space für Schüler-App", value: ordner.spaces[name] != nil ? "„Hausaufgaben \(name)“ ✓" : "noch nicht angelegt")
            if !angelegt || ordner.spaces[name] == nil {
                Button {
                    Task {
                        do { try await byCS.anlegen(k, store: store); fehler = nil } catch { fehler = error.localizedDescription }
                        await KlassenOrdner.shared.hochladen(store, abo, erzwingen: true)
                    }
                } label: { Label("Im ByCS-Drive anlegen (ich bin Klassenleitung)", systemImage: "folder.badge.plus") }
                .disabled(byCS.laeuft)
            } else {
                Button { schuelerEinladen = k } label: { Label("Schüler zur Schüler-App einladen …", systemImage: "person.badge.plus") }
            }
        } header: { Text("Klasse über ByCS") } footer: {
            Text("Im Space „Klasse \(name)“ liegen nur Klassenname, Fächer und die Namen der Schüler mit Fächerwahl. Förderbedarf, Adressen und Medikamente bleiben verschlüsselt nur bei dir.")
        }
        if angelegt {
            Section {
                ForEach(k.lehrkraefte ?? []) { lk in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lk.name)
                        FaecherAuswahl(faecher: Binding(get: { lk.faecher }, set: { f in
                            var n = lk; n.faecher = f
                            Task { await byCS.faecherAendern(n, in: k, store: store) }
                        }))
                    }
                }
                TextField("Lehrkraft im ByCS-Verzeichnis suchen", text: $suche)
                ForEach(treffer) { p in
                    Button { gewaehlt = p; neueFaecher = [] } label: {
                        Label(p.name, systemImage: gewaehlt?.id == p.id ? "checkmark.circle.fill" : "plus.circle")
                    }
                    .disabled((k.lehrkraefte ?? []).contains { $0.id == p.id })
                }
                if let p = gewaehlt {
                    FaecherAuswahl(faecher: $neueFaecher)
                    Button {
                        Task {
                            do {
                                try await byCS.einladen(p, faecher: neueFaecher, in: k, store: store)
                                gewaehlt = nil; suche = ""; fehler = nil
                            } catch { fehler = error.localizedDescription }
                        }
                    } label: { Label("\(p.name) einladen", systemImage: "person.crop.circle.badge.plus") }
                    .disabled(neueFaecher.isEmpty || byCS.laeuft)
                }
            } header: { Text("Lehrkräfte der Klasse") } footer: {
                Text("Eingeladene Lehrkräfte bekommen die Klasse mit Schülerliste in ihre App, sehen die Hausaufgaben und Probentermine aller Lehrkräfte der Klasse und können dir ihre Notenlisten schicken. Die Notenlisten siehst nur du.")
            }
        }
    }

    private func suchen() async {
        let t = suche.trimmingCharacters(in: .whitespaces)
        guard t.count >= 3 else { treffer = []; return }
        try? await Task.sleep(nanoseconds: 350_000_000)
        guard !Task.isCancelled else { return }
        treffer = Array(((try? await DriveAPI.personen(t)) ?? []).prefix(8))
    }
}
