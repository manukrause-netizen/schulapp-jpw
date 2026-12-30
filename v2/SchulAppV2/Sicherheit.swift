import Foundation
import SwiftUI

// Sicherheitsnetz (Version 2): Rückgängig, Papierkorb und Sicherungen.
// Alle drei arbeiten auf dem ganzen SyncDocument. Neue Listen im SyncDocument daher auch in `alleListen` eintragen.

// MARK: - Alle Listen durchlaufen

/// Wird für jede Liste des Dokuments einmal aufgerufen (Swift kennt keine generischen Closures).
protocol ListenBesucher {
    mutating func besuche<T: SyncRecord>(_ pfad: WritableKeyPath<SyncDocument, [T]>, _ name: String)
}

extension SyncDocument {
    /// Die wichtigste Liste zuerst: Danach richtet sich der Name einer Aktion („Hausaufgabe gelöscht“).
    static func alleListen<B: ListenBesucher>(_ b: inout B) {
        b.besuche(\.klassen, "Klasse")
        b.besuche(\.hausaufgaben, "Hausaufgabe")
        b.besuche(\.nachweise, "Leistungsnachweis")
        b.besuche(\.noten, "Note")
        b.besuche(\.schuelerEintraege, "Akteneintrag")
        b.besuche(\.sitzplaene, "Sitzplan")
        b.besuche(\.aufgaben, "To-do")
        b.besuche(\.termine, "Termin")
        b.besuche(\.listen, "Liste")
        b.besuche(\.planungen, "Stundeneintrag")
        b.besuche(\.taetigkeiten, "Tätigkeit")
        b.besuche(\.belehrungen, "Belehrung")
        b.besuche(\.belehrungsEintraege, "Belehrungseintrag")
        b.besuche(\.planStunden, "Stundenplan")
        b.besuche(\.klassenStunden, "Klassenstundenplan")
        b.besuche(\.aufsichten, "Aufsicht")
        b.besuche(\.lernbereiche, "Lernbereich")
        b.besuche(\.zeugnisse, "Zeugnis")
        b.besuche(\.zeugnisBausteine, "Textbaustein")
        b.besuche(\.quali, "Qualieintrag")
        b.besuche(\.proben, "Probe")
        b.besuche(\.tafeln, "Tafelbild")
        b.besuche(\.papierkorb, "Papierkorb")
    }

    /// Beschriftungen, die im Papierkorb und bei „Rückgängig“ helfen, den Eintrag wiederzuerkennen.
    fileprivate func beschreibung<T: SyncRecord>(_ r: T) -> String {
        func kind(_ klasse: UUID, _ id: UUID) -> String {
            klassen.first { $0.id == klasse }?.schueler?.first { $0.id == id }.map { "\($0.vorname) \($0.nachname)" } ?? ""
        }
        func klasse(_ id: UUID) -> String { klassen.first { $0.id == id }?.name ?? "" }
        let teile: [String]
        switch r {
        case let x as Klasse: teile = [x.name]
        case let x as Hausaufgabe: teile = [klasse(x.klasse), x.fach, x.text]
        case let x as Leistungsnachweis: teile = [klasse(x.klasse), x.fach, x.art.rawValue, x.thema]
        case let x as Note: teile = [kind(x.klasse, x.schueler), x.fach, "Note \(x.note)"]
        case let x as SchuelerEintrag: teile = [kind(x.klasse, x.schueler), x.art.rawValue, x.fach, x.text]
        case let x as Aufgabe: teile = [x.text]
        case let x as Termin: teile = [x.titel]
        case let x as Liste: teile = [klasse(x.klasse), x.titel]
        case let x as Taetigkeit: teile = [x.art.rawValue, x.text]
        case let x as StundenPlanung: teile = [klasse(x.klasse), x.fach, x.thema]
        case let x as PlanStunde: teile = [klasse(x.klasse), x.fach]
        case let x as Sitzplan: teile = [klasse(x.klasse)]
        case let x as Tafelbild: teile = [x.name]
        default: teile = []
        }
        return teile.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

extension SyncRecord {
    /// Gleicher Inhalt, auch wenn die Änderungszeit abweicht.
    func gleicherInhalt(_ b: Self) -> Bool {
        var x = b
        x.geaendert = geaendert
        return self == x
    }
}

// MARK: - Unterschied zwischen zwei Ständen

/// Vergleicht zwei Stände und sammelt die geänderten Einträge (vorher und nachher).
struct Unterschied: ListenBesucher {
    let vorher: SyncDocument
    let nachher: SyncDocument
    /// Nur die Einträge, die sich geändert haben, in der alten bzw. neuen Fassung.
    private(set) var alt = SyncDocument()
    private(set) var neu = SyncDocument()
    /// Einträge, die vorher da waren und nachher gelöscht sind (alte Fassung, für den Papierkorb).
    private(set) var geloeschte = SyncDocument()
    private(set) var aktion = ""
    private(set) var geloeschtText = ""
    private(set) var geloeschtAnzahl = 0
    /// Betroffene Listen.
    private(set) var listen: [String] = []

    init(_ vorher: SyncDocument, _ nachher: SyncDocument) {
        self.vorher = vorher
        self.nachher = nachher
        SyncDocument.alleListen(&self)
    }

    var istLeer: Bool { listen.isEmpty }

    mutating func besuche<T: SyncRecord>(_ pfad: WritableKeyPath<SyncDocument, [T]>, _ name: String) {
        let a = vorher[keyPath: pfad], b = nachher[keyPath: pfad]
        guard a != b else { return }
        let alteNachID = Dictionary(a.map { ($0.id, $0) }, uniquingKeysWith: { x, _ in x })
        var neueIDs = Set<UUID>()
        var weg: [T] = [], dazu = 0, geaendert = 0, erster: T?
        for r in b {
            neueIDs.insert(r.id)
            let v = alteNachID[r.id]
            if let v, v.gleicherInhalt(r) { continue }
            if v == nil && r.geloescht { continue }
            neu[keyPath: pfad].append(r)
            if let v { alt[keyPath: pfad].append(v) }
            if let v, !v.geloescht, r.geloescht { weg.append(v) }
            else if v == nil || v?.geloescht == true { dazu += 1 }
            else { geaendert += 1 }
            if erster == nil { erster = r.geloescht ? v : r }
        }
        // Ganz verschwundene Einträge (sollte es nicht geben) wie gelöschte behandeln.
        for r in a where !neueIDs.contains(r.id) && !r.geloescht { alt[keyPath: pfad].append(r); weg.append(r) }
        guard !weg.isEmpty || dazu > 0 || geaendert > 0 else { return }
        listen.append(name)
        geloeschte[keyPath: pfad] = weg
        if !weg.isEmpty, name != "Papierkorb" {
            geloeschtAnzahl += weg.count
            if geloeschtText.isEmpty {
                let t = vorher.beschreibung(weg[0])
                geloeschtText = t.isEmpty ? name : (name == "Klasse" || name == "Leistungsnachweis" ? "\(name) \(t)" : t)
            }
        }
        if aktion.isEmpty {
            let n = weg.count + dazu + geaendert
            let was = !weg.isEmpty ? "gelöscht" : (dazu > 0 ? "eingetragen" : "geändert")
            aktion = n > 1 ? "\(name): \(n) \(was)" : "\(name) \(was)"
        }
    }
}

/// Setzt Einträge auf eine frühere Fassung zurück. Die Änderungszeit ist neu, damit die Rücknahme
/// beim Abgleich auf allen Geräten gewinnt.
private struct Ruecksetzer: ListenBesucher {
    var doc: SyncDocument
    let alt: SyncDocument
    let neu: SyncDocument
    let zeit: Date
    /// true: nur zurücksetzen, was seit der Aktion nicht mehr verändert wurde.
    let nurUnveraendert: Bool
    var uebersprungen = 0
    var zurueckgesetzt = 0

    mutating func besuche<T: SyncRecord>(_ pfad: WritableKeyPath<SyncDocument, [T]>, _ name: String) {
        let a = Dictionary(alt[keyPath: pfad].map { ($0.id, $0) }, uniquingKeysWith: { x, _ in x })
        let n = neu[keyPath: pfad]
        var liste = doc[keyPath: pfad]
        var stelle = Dictionary(liste.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { x, _ in x })
        var fertig = Set<UUID>()
        for r in n {
            fertig.insert(r.id)
            guard let i = stelle[r.id] else { continue }
            if nurUnveraendert && !liste[i].gleicherInhalt(r) { uebersprungen += 1; continue }
            var ziel = a[r.id] ?? r
            if a[r.id] == nil { ziel.geloescht = true }
            ziel.geaendert = zeit
            liste[i] = ziel
            zurueckgesetzt += 1
        }
        for r in alt[keyPath: pfad] where !fertig.contains(r.id) {
            var ziel = r
            ziel.geaendert = zeit
            if let i = stelle[r.id] { liste[i] = ziel } else { stelle[r.id] = liste.count; liste.append(ziel) }
            zurueckgesetzt += 1
        }
        doc[keyPath: pfad] = liste
    }
}

/// Eine Aktion, die sich zurücknehmen lässt. Liegt nur im Arbeitsspeicher.
struct RueckAktion: Identifiable {
    let id = UUID()
    let name: String
    let zeit: Date
    let alt: SyncDocument
    var neu: SyncDocument
    let geloescht: Bool
    let listen: [String]
}

// MARK: - Papierkorb

/// Gelöschtes liegt 7 Tage hier und lässt sich zurückholen. Danach wird der Inhalt geleert.
/// Ein Eintrag je Aktion: Ein Leistungsnachweis kommt mit allen Noten zurück.
struct PapierkorbEintrag: SyncRecord {
    static let tage = 7
    var id = UUID()
    var titel: String = ""
    var anzahl: Int = 1
    var geloeschtAm = Date()
    /// Die gelöschten Einträge in ihrer letzten Fassung. nil = geleert.
    var inhalt: SyncDocument?
    var geaendert = Date()
    var geloescht = false
}

extension SyncDocument {
    /// Legt gelöschte Einträge in den Papierkorb und leert, was älter als 7 Tage ist.
    mutating func papierkorbPflegen(_ u: Unterschied?) {
        if let u, u.geloeschtAnzahl > 0 {
            papierkorb.append(PapierkorbEintrag(titel: String(u.geloeschtText.prefix(120)), anzahl: u.geloeschtAnzahl,
                                                inhalt: { var d = u.geloeschte; d.papierkorb = []; return d }()))
        }
        let grenze = Date().addingTimeInterval(-Double(PapierkorbEintrag.tage) * 24 * 3600)
        for i in papierkorb.indices where !papierkorb[i].geloescht && papierkorb[i].geloeschtAm < grenze {
            papierkorb[i].geloescht = true
            papierkorb[i].geaendert = Date()
        }
    }
}

extension SyncStore {
    var papierkorb: [PapierkorbEintrag] {
        doc.papierkorb.aktiv.filter { $0.inhalt != nil }.sorted { $0.geloeschtAm > $1.geloeschtAm }
    }

    func zurueckholen(_ e: PapierkorbEintrag) {
        guard let inhalt = e.inhalt else { return }
        aendern("Zurückgeholt", papierkorb: false) { d in
            var r = Ruecksetzer(doc: d, alt: inhalt, neu: SyncDocument(), zeit: Date(), nurUnveraendert: false)
            SyncDocument.alleListen(&r)
            d = r.doc
            if let i = d.papierkorb.firstIndex(where: { $0.id == e.id }) {
                d.papierkorb[i].geloescht = true
                d.papierkorb[i].geaendert = Date()
            }
        }
    }

    func endgueltigLoeschen(_ e: PapierkorbEintrag) {
        aendern(rueckgaengig: false, papierkorb: false) { d in
            if let i = d.papierkorb.firstIndex(where: { $0.id == e.id }) {
                d.papierkorb[i].geloescht = true
                d.papierkorb[i].geaendert = Date()
            }
        }
        // „Rückgängig“ soll den Inhalt danach nicht mehr kennen.
        aktionenVergessen()
    }

    func papierkorbLeeren() {
        aendern(rueckgaengig: false, papierkorb: false) { d in
            for i in d.papierkorb.indices where !d.papierkorb[i].geloescht {
                d.papierkorb[i].geloescht = true
                d.papierkorb[i].geaendert = Date()
            }
        }
        aktionenVergessen()
    }

    /// Nimmt die letzte Aktion zurück. Was inzwischen (z. B. am anderen Gerät) geändert wurde, bleibt stehen.
    func rueckgaengig() {
        guard let a = letzteAktionEntnehmen() else { return }
        var rest = 0
        aendern(rueckgaengig: false, papierkorb: false) { d in
            var r = Ruecksetzer(doc: d, alt: a.alt, neu: a.neu, zeit: Date(), nurUnveraendert: true)
            SyncDocument.alleListen(&r)
            d = r.doc
            rest = r.uebersprungen
        }
        if a.name == Konfliktkopie.aktion { konfliktkopienZurueckgenommen() }
        zeigeHinweis(rest == 0 ? "Rückgängig: \(a.name)" : "Teilweise rückgängig, \(rest) inzwischen geändert")
    }
}

// MARK: - Sicherungen

/// Frühere Stände, verschlüsselt mit demselben Schlüssel wie die Sync-Datei und nur auf diesem Gerät.
struct Sicherung: Identifiable, Hashable {
    let url: URL
    let zeit: Date
    var id: URL { url }
}

enum SicherungsOrdner {
    /// So lange bleibt eine Sicherung je Tag.
    static let tage = 14

    static var ordner: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SchulAppV2/Sicherungen", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func liste() -> [Sicherung] {
        let dateien = (try? FileManager.default.contentsOfDirectory(at: ordner, includingPropertiesForKeys: nil)) ?? []
        return dateien.compactMap { u in
            guard u.pathExtension == "sync", let s = Double(u.deletingPathExtension().lastPathComponent) else { return nil }
            return Sicherung(url: u, zeit: Date(timeIntervalSince1970: s))
        }
        .sorted { $0.zeit > $1.zeit }
    }

    static func schreiben(_ daten: Data) throws {
        let url = ordner.appendingPathComponent("\(Int(Date().timeIntervalSince1970)).sync")
        #if os(iOS)
        try daten.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try daten.write(to: url, options: .atomic)
        #endif
        ausduennen()
    }

    /// Von heute alle (höchstens 6), davor eine je Tag, nach 14 Tagen keine mehr.
    static func ausduennen() {
        let heute = Tag.start(Date())
        var gesehen: [Date: Int] = [:]
        for s in liste() {
            let tag = Tag.start(s.zeit)
            let n = gesehen[tag, default: 0]
            gesehen[tag] = n + 1
            if tag < Tag.plus(heute, -tage) || n >= (tag == heute ? 6 : 1) { try? FileManager.default.removeItem(at: s.url) }
        }
    }
}

/// Zählt Einträge zweier Stände für die Vorschau.
private struct Zaehler: ListenBesucher {
    let damals: SyncDocument
    let jetzt: SyncDocument
    var zeilen: [(name: String, damals: Int, jetzt: Int)] = []
    static let mehrzahl = ["Klasse": "Klassen", "Hausaufgabe": "Hausaufgaben", "Leistungsnachweis": "Leistungsnachweise", "Note": "Noten",
                           "Akteneintrag": "Einträge in Schülerakten", "To-do": "To-dos", "Termin": "Eigene Termine", "Liste": "Listen",
                           "Stundeneintrag": "Stundeneinträge", "Zeugnis": "Zeugnisse", "Belehrungseintrag": "Belehrungseinträge"]
    mutating func besuche<T: SyncRecord>(_ pfad: WritableKeyPath<SyncDocument, [T]>, _ name: String) {
        guard let m = Self.mehrzahl[name] else { return }
        let a = damals[keyPath: pfad].aktiv.count, b = jetzt[keyPath: pfad].aktiv.count
        if a > 0 || b > 0 { zeilen.append((m, a, b)) }
    }
}

struct SicherungenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var liste: [Sicherung] = []
    @State private var ansehen: Sicherung?
    @State private var leerenFragen = false

    var body: some View {
        Form {
            Section {
                if let a = store.letzteAktion {
                    Button { store.rueckgaengig() } label: { Label("Rückgängig: \(a.name)", systemImage: "arrow.uturn.backward") }
                } else {
                    Text("Seit dem Start der App hast du noch nichts geändert.").foregroundStyle(.secondary)
                }
            } header: { Text("Letzte Aktion") }

            Section {
                if store.papierkorb.isEmpty { Text("Leer").foregroundStyle(.secondary) }
                ForEach(store.papierkorb) { e in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.titel).lineLimit(2)
                            Text("gelöscht \(Tag.relativ(e.geloeschtAm)), \(e.geloeschtAm.formatted(date: .omitted, time: .shortened)) Uhr"
                                 + (e.anzahl > 1 ? ", \(e.anzahl) Einträge" : ""))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Button("Zurückholen") { store.zurueckholen(e) }.buttonStyle(.bordered)
                    }
                    .contextMenu {
                        Button("Endgültig löschen", systemImage: "trash", role: .destructive) { store.endgueltigLoeschen(e) }
                    }
                }
                if !store.papierkorb.isEmpty {
                    Button("Papierkorb leeren", role: .destructive) { leerenFragen = true }
                }
            } header: { Text("Papierkorb") } footer: {
                Text("Gelöschtes liegt hier \(PapierkorbEintrag.tage) Tage, verschlüsselt wie alle Daten. Danach wird es geleert.")
            }

            KonfliktkopienAbschnitt()

            Section {
                Button("Jetzt sichern", systemImage: "externaldrive.badge.plus") {
                    store.sicherungAnlegen()
                    liste = SicherungsOrdner.liste()
                }
                if liste.isEmpty { Text("Noch keine Sicherung").foregroundStyle(.secondary) }
                ForEach(liste) { s in
                    Button { ansehen = s } label: {
                        HStack {
                            Text(zeitText(s.zeit)).foregroundStyle(.primary)
                            Spacer()
                            Text("Ansehen").foregroundStyle(Color.accentColor)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: { Text("Sicherungen auf diesem Gerät") } footer: {
                Text("Die App sichert deine Daten jeden Tag verschlüsselt auf diesem Gerät und behält \(SicherungsOrdner.tage) Tage. Gelöschte Einträge können in einer älteren Sicherung noch so lange enthalten sein.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Sicherungen und Papierkorb")
        .onAppear { liste = SicherungsOrdner.liste() }
        .sheet(item: $ansehen) { s in SicherungAnsehen(s: s, titel: zeitText(s.zeit)) }
        .confirmationDialog("Papierkorb endgültig leeren?", isPresented: $leerenFragen, titleVisibility: .visible) {
            Button("Leeren", role: .destructive) { store.papierkorbLeeren() }
        }
    }

    private func zeitText(_ d: Date) -> String {
        let t = Tag.relativ(d)
        return t.prefix(1).uppercased() + t.dropFirst() + ", " + d.formatted(date: .omitted, time: .shortened) + " Uhr"
    }
}

/// Vorschau einer Sicherung: damals und jetzt nebeneinander, dann zurückholen.
struct SicherungAnsehen: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let s: Sicherung
    let titel: String
    @State private var stand: SyncDocument?
    @State private var fehler: String?

    var body: some View {
        NavigationStack {
            Form {
                if let stand {
                    Section {
                        Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                            GridRow {
                                Text("")
                                Text("damals").gridColumnAlignment(.trailing)
                                Text("jetzt").gridColumnAlignment(.trailing)
                            }
                            .font(.subheadline).foregroundStyle(.secondary)
                            ForEach(zeilen(stand), id: \.name) { z in
                                GridRow {
                                    Text(z.name)
                                    Text("\(z.damals)").monospacedDigit()
                                    Text("\(z.jetzt)").monospacedDigit().fontWeight(z.damals == z.jetzt ? .regular : .bold)
                                }
                            }
                        }
                    } footer: {
                        Text("Beim Zurückholen wird zuerst der jetzige Stand gesichert. Du kannst also wieder zurück. Der zurückgeholte Stand gilt danach auf allen deinen Geräten.")
                    }
                    Section {
                        Button("Diesen Stand zurückholen", systemImage: "clock.arrow.circlepath") {
                            store.wiederherstellen(stand)
                            dismiss()
                        }
                    }
                } else if let fehler {
                    Label(fehler, systemImage: "exclamationmark.triangle").foregroundStyle(Palette.terrakotta)
                } else {
                    ProgressView("Wird geöffnet …")
                }
            }
            .formStyle(.grouped)
            .navigationTitle(titel)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Schließen") { dismiss() } } }
            .task {
                do { stand = try await store.sicherungLesen(s) }
                catch { fehler = "Diese Sicherung lässt sich nicht öffnen. " + error.localizedDescription }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 480)
        #endif
    }

    private func zeilen(_ stand: SyncDocument) -> [(name: String, damals: Int, jetzt: Int)] {
        var z = Zaehler(damals: stand, jetzt: store.doc)
        SyncDocument.alleListen(&z)
        return z.zeilen
    }
}

extension SyncStore {
    /// Holt einen gesicherten Stand zurück: Jeder abweichende Eintrag bekommt die Fassung von damals,
    /// seitdem Hinzugekommenes wird gelöscht. Der jetzige Stand wird vorher gesichert.
    func wiederherstellen(_ stand: SyncDocument) {
        sicherungAnlegen()
        aendern("Sicherung zurückgeholt", papierkorb: false) { d in
            var damals = stand
            damals.papierkorb = d.papierkorb   // der Papierkorb bleibt, wie er ist
            let u = Unterschied(damals, d)
            var r = Ruecksetzer(doc: d, alt: u.alt, neu: u.neu, zeit: Date(), nurUnveraendert: false)
            SyncDocument.alleListen(&r)
            d = r.doc
            if stand.einstellungen != d.einstellungen {
                d.einstellungen = stand.einstellungen
                d.einstellungen.geaendert = Date()
            }
        }
        zeigeHinweis("Sicherung zurückgeholt")
    }
}

// MARK: - Hinweis mit „Rückgängig“

/// Kurzer Hinweis unten: nach dem Löschen mit „Rückgängig“, sonst nur die Meldung.
struct AktionsHinweis: View {
    @EnvironmentObject private var store: SyncStore

    var body: some View {
        if let h = store.hinweis {
            HStack(spacing: 14) {
                Text(h.text).lineLimit(2)
                if h.mitRueckgaengig {
                    Button("Rückgängig") { store.rueckgaengig() }.fontWeight(.semibold).buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
            }
            .font(.callout)
            .padding(.horizontal, 20).frame(minHeight: 48)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1)))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
            .padding(.bottom, 16)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityElement(children: .contain)
        }
    }
}
