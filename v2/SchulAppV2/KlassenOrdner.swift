import SwiftUI
import CryptoKit

// Schüler-App „Mein Hausaufgabenheft“ (v2-schueler/): Jede Klasse hat im ByCS-Drive einen Space „Hausaufgaben <Klasse>“.
// Die Schüler sind dort mit Leserechten eingeladen, Lehrkräfte mit Bearbeitungsrechten.
// Jede Lehrkraft schreibt automatisch eine Datei „<kennung>.json“ (Klassenfeed) hinein: nur Fach, Aufgabe,
// Fälligkeit und Probentermine, keine Schülerdaten.

// MARK: - Hochladen

@MainActor
final class KlassenOrdner: ObservableObject {
    static let shared = KlassenOrdner()

    @Published private(set) var laeuft = false
    @Published private(set) var letzterUpload: Date?
    @Published private(set) var fehler: String?
    /// Gefundene Klassen-Spaces (Klassenname → Space).
    @Published private(set) var spaces: [String: DriveSpace] = [:]
    private var spacesStand: Date?
    private var geplant: Task<Void, Never>?
    /// Zuletzt hochgeladener Inhalt je Klasse (Prüfsumme), damit nur Änderungen geschrieben werden.
    private var hochgeladen: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: "v2.klassenfeedStand") as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: "v2.klassenfeedStand") }
    }

    static func spaceName(_ klasse: String) -> String { Klassenfeed.spacePraefix + klasse.trimmingCharacters(in: .whitespaces) }

    /// Klassen-Spaces neu einlesen (höchstens alle 10 Minuten, außer `erzwingen`).
    func spacesLaden(erzwingen: Bool = false) async throws {
        if !erzwingen, let s = spacesStand, Date().timeIntervalSince(s) < 600 { return }
        var neu: [String: DriveSpace] = [:]
        for s in try await DriveAPI.spaces() {
            if let k = Klassenfeed.klasse(ausSpace: s.name) { neu[k] = s }
        }
        spaces = neu
        spacesStand = Date()
    }

    /// Nach Änderungen: in 5 Sekunden hochladen (mehrere Änderungen werden zusammengefasst).
    func planen(_ store: SyncStore, _ abo: KalenderAbo) {
        guard store.doc.einstellungen.schuelerApp?.aktiv == true else { return }
        geplant?.cancel()
        geplant = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.hochladen(store, abo)
        }
    }

    /// Schreibt für jede eigene Klasse mit Space die Datei dieser Lehrkraft.
    func hochladen(_ store: SyncStore, _ abo: KalenderAbo, erzwingen: Bool = false) async {
        guard let e = store.doc.einstellungen.schuelerApp, e.aktiv || erzwingen, !laeuft else { return }
        laeuft = true
        defer { laeuft = false }
        DriveBrowser.shared.ladeStart()
        await abo.laden(store.doc.einstellungen.aktiveAbos)
        do {
            try await spacesLaden(erzwingen: erzwingen)
            var stand = hochgeladen
            for k in store.klassen {
                let name = k.name.trimmingCharacters(in: .whitespaces)
                guard let space = spaces[name] else { continue }
                let feed = Self.feed(klasse: k, store: store, abo: abo, name: e.name)
                var ohneStand = feed
                ohneStand.stand = ""
                let roh = try ohneStand.daten() + Data((Tag.iso(Date()) + space.id).utf8)
                let pruef = SHA256.hash(data: roh).map { String(format: "%02x", $0) }.joined()
                if !erzwingen, stand[name] == pruef { continue }
                _ = try await DriveAPI.speichern(space, e.kennung + Klassenfeed.dateiEndung, try feed.daten(), typ: "application/json")
                stand[name] = pruef
            }
            hochgeladen = stand
            letzterUpload = Date()
            fehler = nil
        } catch {
            fehler = error.localizedDescription
        }
    }

    /// Inhalt der Datei für eine Klasse: Hausaufgaben der letzten 14 und nächsten 60 Tage, kommende Probentermine.
    static func feed(klasse k: Klasse, store: SyncStore, abo: KalenderAbo, name: String) -> Klassenfeed {
        let heute = Tag.start(Date())
        let ha = store.doc.hausaufgaben.aktiv
            .filter { $0.klasse == k.id && $0.faellig >= Tag.plus(heute, -14) && $0.faellig <= Tag.plus(heute, 60) }
            .sorted { $0.faellig < $1.faellig }
            .map { Klassenfeed.Hausaufgabe(id: $0.id.uuidString, fach: $0.fach, aufgabe: $0.text, hinweis: nil,
                                           gestellt: Tag.iso($0.gestellt), faellig: Tag.iso($0.faellig)) }
        var pr = store.doc.proben.aktiv
            .filter { $0.klasse == k.id && $0.datum >= heute }
            .map { Klassenfeed.Probe(id: $0.id.uuidString, fach: $0.fach, thema: $0.thema,
                                     hinweis: $0.art == .probe ? nil : $0.art.rawValue, datum: Tag.iso($0.datum)) }
        // Klassenarbeiten aus dem Schulmanager-Kalender der Jahrgangsstufe.
        let jg = Int(k.name.prefix { $0.isNumber })
        for e in abo.klassenarbeiten(jahrgang: jg) where e.beginn >= heute && passt(e.titel, zu: k.name) {
            pr.append(Klassenfeed.Probe(id: "sm-" + e.id, fach: fach(aus: e.titel), thema: e.titel, hinweis: nil,
                                        datum: Tag.iso(e.beginn)))
        }
        pr.sort { $0.datum < $1.datum }
        return Klassenfeed(klasse: k.name, lehrkraft: name.isEmpty ? nil : name,
                           schule: Schulprofil.name.isEmpty ? nil : Schulprofil.name, stand: Date(),
                           hausaufgaben: ha, proben: pr, stundenplan: stundenplan(klasse: k, store: store))
    }

    /// Klassenstundenplan für das Schülerheft, nil wenn diese Lehrkraft für die Klasse nie einen angelegt hat.
    /// Gelöschte Stunden zählen für den Stand mit, damit auch ein geleerter Plan als neuester gilt.
    static func stundenplan(klasse k: Klasse, store: SyncStore) -> Klassenfeed.Stundenplan? {
        let alle = store.doc.klassenStunden.filter { $0.klasse == k.id }
        guard let neuester = alle.map(\.geaendert).max() else { return nil }
        let stunden = alle.aktiv
            .sorted { ($0.wochentag, $0.stunde) < ($1.wochentag, $1.stunde) }
            .map { s in
                Klassenfeed.Stundenplan.Stunde(
                    tag: s.wochentag, stunde: s.stunde, fach: s.fach,
                    weitereFaecher: (s.weitereFaecher ?? []).isEmpty ? nil : s.weitereFaecher,
                    lehrkraft: s.lehrkraft.trimmingCharacters(in: .whitespaces).isEmpty ? nil : s.lehrkraft.trimmingCharacters(in: .whitespaces),
                    raum: s.raum.trimmingCharacters(in: .whitespaces).isEmpty ? nil : s.raum.trimmingCharacters(in: .whitespaces))
            }
        return Klassenfeed.Stundenplan(
            stand: ISO8601DateFormatter().string(from: neuester),
            zeiten: Schuljahr.stunden.map { Klassenfeed.Stundenplan.Zeit(beginn: $0.beginn, ende: $0.ende, name: nil) },
            pausen: Schuljahr.pausen.sorted { $0.beginn < $1.beginn }
                .map { Klassenfeed.Stundenplan.Zeit(beginn: $0.beginn, ende: $0.ende, name: $0.name) },
            stunden: stunden)
    }

    /// Nennt der Titel einer Klassenarbeit andere Klassen (z. B. „7b Mathe“), gehört er nicht zu dieser Klasse.
    static func passt(_ titel: String, zu klasse: String) -> Bool {
        let eigene = klasse.lowercased().replacingOccurrences(of: " ", with: "")
        let muster = try? NSRegularExpression(pattern: "(?<![0-9a-z])([5-9]|10)\\s?([a-z]{1,2})(?![a-z])", options: .caseInsensitive)
        let ns = titel as NSString
        let treffer = muster?.matches(in: titel, range: NSRange(location: 0, length: ns.length)) ?? []
        if treffer.isEmpty { return true }
        return treffer.contains { m in
            (ns.substring(with: m.range(at: 1)) + ns.substring(with: m.range(at: 2))).lowercased() == eigene
        }
    }

    /// Fach aus dem Titel einer Klassenarbeit (Name oder übliche Kurzform), sonst „Probe“.
    static func fach(aus titel: String) -> String {
        let t = titel.lowercased()
        if let f = Faecher.alle.first(where: { t.contains($0.lowercased()) }) { return f }
        let kurz: [(String, String)] = [("mathe", "Mathematik"), ("deutsch", "Deutsch"), ("englisch", "Englisch"),
                                        ("gpg", "Geschichte/Politik/Geographie"), ("nt", "Natur und Technik"),
                                        ("wib", "Wirtschaft und Beruf"), ("wik", "Wirtschaft und Kommunikation"),
                                        ("es", "Ernährung und Soziales"), ("te", "Technik"), ("reli", "Katholische Religionslehre"),
                                        ("ethik", "Ethik"), ("inf", "Informatik")]
        let woerter = Set(t.split { !$0.isLetter }.map(String.init))
        for (k, f) in kurz where woerter.contains(k) || (k.count > 3 && t.contains(k)) { return f }
        return "Probe"
    }
}

// MARK: - ByCS-Drive: Mitglieder eines Spaces

struct SpaceMitglied: Identifiable, Hashable {
    let id: String
    let name: String
    let darfBearbeiten: Bool
}

extension DriveAPI {
    /// Rollen-ID „Kann anzeigen“ von oCIS (Space Viewer).
    private static let lesenRollen = ["a8d5fe5e-96e3-418d-825b-534dbdf22b99", "b1e2218d-eef8-4d4c-b82d-0f1a1b48f3b5"]

    /// Mitglieder eines Spaces mit ihren Rechten.
    static func mitglieder(drive: String) async throws -> [SpaceMitglied] {
        let (j, _) = try await json("/graph/v1beta1/drives/\(drive)/root/permissions")
        return (j["value"] as? [[String: Any]] ?? []).compactMap { p in
            guard let u = (p["grantedToV2"] as? [String: Any])?["user"] as? [String: Any], let id = u["id"] as? String else { return nil }
            let rollen = p["roles"] as? [String] ?? []
            return SpaceMitglied(id: id, name: u["displayName"] as? String ?? id,
                                 darfBearbeiten: !rollen.contains { lesenRollen.contains($0) })
        }
    }

    /// Lädt jemanden nur mit Leserechten in einen Space ein (Schüler).
    static func einladenLesend(drive: String, nutzer: String) async throws {
        let (jetzt, _) = try await json("/graph/v1beta1/drives/\(drive)/root/permissions")
        let erlaubt = jetzt["@libre.graph.permissions.roles.allowedValues"] as? [[String: Any]] ?? []
        let ids = erlaubt.compactMap { $0["id"] as? String }
        var kandidaten = lesenRollen.filter { ids.contains($0) }
        for r in erlaubt {
            let text = (r["displayName"] as? String ?? "") + " " + (r["description"] as? String ?? "")
            if text.range(of: "view|anzeig|lesen|betracht", options: [.regularExpression, .caseInsensitive]) != nil,
               text.range(of: "edit|bearbeit|manag|verwalt|upload|hochlad", options: [.regularExpression, .caseInsensitive]) == nil,
               let id = r["id"] as? String { kandidaten.append(id) }
        }
        if erlaubt.isEmpty { kandidaten += lesenRollen }
        var grund = "keine passende Rolle"
        var gesehen = Set<String>()
        for rolle in kandidaten where gesehen.insert(rolle).inserted {
            let body: [String: Any] = ["recipients": [["objectId": nutzer, "@libre.graph.recipient.type": "user"]],
                                       "roles": [rolle]]
            let (j, code) = try await json("/graph/v1beta1/drives/\(drive)/root/invite", methode: "POST", body: body,
                                           erlaubt: [400, 403, 409])
            if (200..<300).contains(code) || code == 409 { return }
            grund = "\(code) " + (((j["error"] as? [String: Any])?["message"] as? String) ?? "")
        }
        throw DriveFehler.http(0, "Einladung abgelehnt: " + grund)
    }

    /// Nur Personen (keine Gruppen) suchen.
    static func personen(_ text: String) async throws -> [DrivePerson] {
        try await suche(text).filter { !$0.gruppe }
    }
}

// MARK: - Einstellungen → Sync → Schüler-App

struct SchuelerAppEinstellungenView: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @ObservedObject private var ordner = KlassenOrdner.shared
    @State private var name = ""
    @State private var laedt = false
    @State private var meldung: String?
    @State private var einrichten: Klasse?

    private var e: SchuelerAppEinstellungen? { store.doc.einstellungen.schuelerApp }

    var body: some View {
        Section {
            Toggle("Hausaufgaben an die Schüler-App senden", isOn: Binding(
                get: { e?.aktiv ?? false },
                set: { an in aendern { $0.aktiv = an } }))
            if e != nil {
                TextField("Mein Name für die Schüler (z. B. Hr. Krause)", text: $name)
                    .onSubmit(nameSichern)
                    .onDisappear(perform: nameSichern)
                ForEach(store.klassen) { k in
                    HStack {
                        Text(k.name).frame(minWidth: 40, alignment: .leading)
                        if ordner.spaces[k.name.trimmingCharacters(in: .whitespaces)] != nil {
                            Label("Klassenordner vorhanden", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green).font(.callout)
                        } else {
                            Text("noch kein Klassenordner").foregroundStyle(.secondary).font(.callout)
                        }
                        Spacer()
                        Button(ordner.spaces[k.name.trimmingCharacters(in: .whitespaces)] == nil ? "Anlegen …" : "Mitglieder …") {
                            einrichten = k
                        }
                    }
                    .frame(minHeight: 36)
                }
                HStack {
                    Button {
                        Task {
                            await ordner.hochladen(store, abo, erzwingen: true)
                            meldung = ordner.fehler ?? "Hausaufgaben übertragen."
                        }
                    } label: { Label("Jetzt übertragen", systemImage: "arrow.up.circle") }
                    .disabled(ordner.laeuft)
                    Spacer()
                    if ordner.laeuft || laedt { ProgressView().controlSize(.small) }
                }
                if let d = ordner.letzterUpload {
                    LabeledContent("Zuletzt übertragen") { Text(d, format: .dateTime.day().month().hour().minute()) }
                }
                if let f = ordner.fehler ?? meldung {
                    Text(f).font(.callout).foregroundStyle(ordner.fehler != nil ? Color.red : Color.secondary)
                }
            }
        } header: {
            Text("Schüler-App „Schülerheft“")
        } footer: {
            Text("Für jede Klasse gibt es im ByCS-Drive einen Klassenordner (Space „Hausaufgaben 7a“). Die Schüler sind dort nur mit Leserechten eingeladen und melden sich in der Schüler-App einmal mit ByCS an. Die App schreibt deine Hausaufgaben und die Klassenarbeiten aus dem Schulmanager nach jeder Änderung als eigene Datei hinein, ohne Schülernamen. Dafür musst du im Modul ByCS-Drive angemeldet sein. Kolleginnen und Kollegen fügst du unter „Mitglieder …“ hinzu, dann schreiben sie ihre Datei in denselben Ordner.")
        }
        .onAppear { name = e?.name ?? "" }
        .task {
            guard e != nil else { return }
            laedt = true
            DriveBrowser.shared.ladeStart()
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            do { try await ordner.spacesLaden(erzwingen: true) } catch { meldung = error.localizedDescription }
            laedt = false
        }
        .sheet(item: $einrichten, onDismiss: { Task { try? await ordner.spacesLaden(erzwingen: true) } }) { k in
            KlassenOrdnerEinrichten(klasse: k)
        }
    }

    private func nameSichern() {
        let t = name.trimmingCharacters(in: .whitespaces)
        if e != nil, t != e?.name { aendern { $0.name = t } }
    }

    private func aendern(_ f: (inout SchuelerAppEinstellungen) -> Void) {
        store.aendern(rueckgaengig: false, papierkorb: false) { d in
            var s = d.einstellungen.schuelerApp ?? .neu()
            f(&s)
            d.einstellungen.schuelerApp = s
            d.einstellungen.geaendert = Date()
        }
    }
}

/// Klassenordner anlegen, Schüler (Leserechte) und Lehrkräfte (Bearbeiten) einladen.
struct KlassenOrdnerEinrichten: View {
    let klasse: Klasse
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @ObservedObject private var ordner = KlassenOrdner.shared
    @Environment(\.dismiss) private var dismiss

    /// Zuordnung Schüler der Klassenliste → ByCS-Konto.
    struct Zuordnung: Identifiable {
        let schueler: Schueler
        var treffer: [DrivePerson] = []
        var gewaehlt: DrivePerson?
        var gesucht = false
        var id: UUID { schueler.id }
    }

    @State private var space: DriveSpace?
    @State private var mitglieder: [SpaceMitglied] = []
    @State private var zuordnung: [Zuordnung] = []
    @State private var laeuft = false
    @State private var protokoll: [String] = []
    @State private var lkSuche = ""
    @State private var lkTreffer: [DrivePerson] = []

    private var spaceName: String { KlassenOrdner.spaceName(klasse.name) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Space", value: spaceName)
                    if space == nil {
                        Button {
                            Task { await anlegen() }
                        } label: { Label("Klassenordner im ByCS-Drive anlegen", systemImage: "folder.badge.plus") }
                        .disabled(laeuft)
                    } else {
                        LabeledContent("Mitglieder", value: "\(mitglieder.filter { !$0.darfBearbeiten }.count) Schüler, \(mitglieder.filter(\.darfBearbeiten).count) Lehrkräfte")
                    }
                }

                if space != nil {
                    Section {
                        if (klasse.schueler ?? []).isEmpty {
                            Text("In der Klasse sind noch keine Schüler eingetragen (Einstellungen → Klassen).").foregroundStyle(.secondary)
                        }
                        ForEach($zuordnung) { $z in
                            zeile($z)
                        }
                        let neu = zuordnung.filter { z in z.gewaehlt.map { p in !mitglieder.contains { $0.id == p.id } } ?? false }
                        Button {
                            Task { await einladen(neu.compactMap(\.gewaehlt), lesend: true) }
                        } label: {
                            Label(neu.isEmpty ? "Alle gefundenen Schüler sind eingeladen" : "\(neu.count) Schüler mit Leserechten einladen",
                                  systemImage: "person.badge.plus")
                        }
                        .disabled(neu.isEmpty || laeuft)
                    } header: {
                        Text("Schüler (nur lesen)")
                    } footer: {
                        Text("Die App sucht jeden Namen aus der Klassenliste im ByCS-Verzeichnis. Steht kein Konto daneben oder mehrere zur Wahl, tippe auf den Namen.")
                    }

                    Section("Lehrkräfte (bearbeiten)") {
                        ForEach(mitglieder.filter(\.darfBearbeiten)) { m in Text(m.name) }
                        TextField("Kollegin oder Kollegen suchen", text: $lkSuche)
                        ForEach(lkTreffer) { p in
                            Button {
                                Task { await einladen([p], lesend: false) }
                            } label: { Label(p.name, systemImage: "plus.circle") }
                            .disabled(laeuft || mitglieder.contains { $0.id == p.id })
                        }
                    }
                }

                if !protokoll.isEmpty {
                    Section("Ergebnis") {
                        ForEach(Array(protokoll.enumerated()), id: \.offset) { Text($0.element).font(.callout) }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Klassenordner \(klasse.name)")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
                if laeuft { ToolbarItem { ProgressView().controlSize(.small) } }
            }
            .task { await laden() }
            .task(id: lkSuche) { await lehrkraftSuchen() }
        }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 600)
        #endif
    }

    @ViewBuilder private func zeile(_ z: Binding<Zuordnung>) -> some View {
        let s = z.wrappedValue
        let drin = s.gewaehlt.map { p in mitglieder.contains { $0.id == p.id } } ?? false
        HStack {
            Text("\(s.schueler.vorname) \(s.schueler.nachname)")
            Spacer()
            if drin {
                Label("eingeladen", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.callout)
            } else if !s.gesucht {
                ProgressView().controlSize(.small)
            } else if s.treffer.isEmpty {
                Text("nicht gefunden").foregroundStyle(.secondary).font(.callout)
            } else {
                Picker("Konto", selection: z.gewaehlt) {
                    Text("– nicht einladen –").tag(DrivePerson?.none)
                    ForEach(s.treffer) { Text($0.name).tag(DrivePerson?.some($0)) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: 260)
            }
        }
    }

    // MARK: Abläufe

    private func laden() async {
        laeuft = true
        defer { laeuft = false }
        do {
            try await ordner.spacesLaden(erzwingen: true)
            space = ordner.spaces[klasse.name.trimmingCharacters(in: .whitespaces)]
            if let space { mitglieder = try await DriveAPI.mitglieder(drive: space.id) }
            if zuordnung.isEmpty { zuordnung = klasse.schuelerSortiert.map { Zuordnung(schueler: $0) } }
            if space != nil { await schuelerSuchen() }
        } catch { protokoll.append(error.localizedDescription) }
    }

    private func anlegen() async {
        laeuft = true
        do {
            _ = try await DriveAPI.spaceAnlegen(spaceName)
            protokoll.append("Space „\(spaceName)“ angelegt.")
            // Die eigene Datei gleich hineinschreiben, damit die Schüler-App etwas findet.
            if store.doc.einstellungen.schuelerApp == nil {
                store.aendern(rueckgaengig: false, papierkorb: false) { d in d.einstellungen.schuelerApp = .neu(); d.einstellungen.geaendert = Date() }
            }
        } catch { protokoll.append(error.localizedDescription) }
        laeuft = false
        await laden()
        await ordner.hochladen(store, abo, erzwingen: true)
    }

    /// Sucht jedes Kind nach Nachnamen und nimmt den Treffer, der auch den Vornamen enthält.
    private func schuelerSuchen() async {
        for i in zuordnung.indices where !zuordnung[i].gesucht {
            let s = zuordnung[i].schueler
            var treffer = (try? await DriveAPI.personen(s.nachname)) ?? []
            let vorname = s.vorname.lowercased()
            let passend = treffer.filter { $0.name.lowercased().contains(vorname) }
            if !passend.isEmpty { treffer = passend }
            zuordnung[i].treffer = treffer
            zuordnung[i].gesucht = true
            // Schon Mitglied? Dann diesen Eintrag wählen.
            if let m = treffer.first(where: { p in mitglieder.contains { $0.id == p.id } }) {
                zuordnung[i].gewaehlt = m
            } else if passend.count == 1 {
                zuordnung[i].gewaehlt = passend[0]
            }
        }
    }

    private func lehrkraftSuchen() async {
        let t = lkSuche.trimmingCharacters(in: .whitespaces)
        guard t.count >= 3 else { lkTreffer = []; return }
        try? await Task.sleep(nanoseconds: 350_000_000)
        guard !Task.isCancelled else { return }
        lkTreffer = Array(((try? await DriveAPI.personen(t)) ?? []).prefix(8))
    }

    private func einladen(_ personen: [DrivePerson], lesend: Bool) async {
        guard let space else { return }
        laeuft = true
        defer { laeuft = false }
        for p in personen {
            do {
                if lesend { try await DriveAPI.einladenLesend(drive: space.id, nutzer: p.id) }
                else { try await DriveAPI.freigeben(drive: space.id, nutzer: p.id) }
                protokoll.append("\(p.name) eingeladen (\(lesend ? "lesen" : "bearbeiten")).")
            } catch { protokoll.append("\(p.name): \(error.localizedDescription)") }
        }
        mitglieder = (try? await DriveAPI.mitglieder(drive: space.id)) ?? mitglieder
        if !lesend { lkSuche = "" }
    }
}
