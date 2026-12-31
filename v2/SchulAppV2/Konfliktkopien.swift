import SwiftUI

/// Speichern zwei Geräte fast gleichzeitig, legt das ByCS-Drive-Programm am Mac die zweite Fassung als
/// „SchulApp (conflicted copy …).sync“ neben die Sync-Datei. Die App führt solche Kopien beim Abgleich
/// von selbst mit dem jetzigen Stand zusammen. Die Dateien löscht sie nie von allein.
struct Konfliktkopie: Identifiable, Equatable {
    enum Status: String {
        case neu, zusammengefuehrt, nichtsNeues
        /// Enthält Klassen, die es hier nicht gibt (z. B. alte Testdaten): nicht ohne Nachfrage übernehmen.
        case fragen
        /// Anderes Passwort, neuere App-Version oder beschädigt.
        case unlesbar
        /// Nach dem Zusammenführen wurde „Rückgängig“ getippt: nicht sicher übernommen, also auch nicht erledigt.
        case zurueckgenommen

        var text: String {
            switch self {
            case .neu: return "Noch nicht geprüft"
            case .zusammengefuehrt: return "Zusammengeführt"
            case .nichtsNeues: return "Nichts Neues enthalten"
            case .fragen: return "Enthält Klassen, die du hier nicht hast"
            case .unlesbar: return "Lässt sich nicht lesen (anderes Sync-Passwort, neuere App oder beschädigt)"
            case .zurueckgenommen: return "Nach „Rückgängig“ nicht sicher übernommen, Datei bleibt liegen"
            }
        }
        var erledigt: Bool { self == .zusammengefuehrt || self == .nichtsNeues }
    }

    let url: URL
    let zeit: Date
    let groesse: Int
    var status: Status = .neu

    /// Ändert sich die Datei, gilt sie als neue Kopie.
    var id: String { "\(url.lastPathComponent)|\(groesse)|\(Int(zeit.timeIntervalSince1970))" }

    /// Ältere Kopien bleiben liegen: Löschvermerke werden nach 180 Tagen entfernt, danach käme Gelöschtes zurück.
    static let hoechstalter: TimeInterval = 150 * 24 * 3600

    static let aktion = "Konfliktkopie zusammengeführt"

    static func istKopie(_ name: String, von datei: String) -> Bool {
        let n = name.precomposedStringWithCanonicalMapping.lowercased()
        let stamm = (datei as NSString).deletingPathExtension.lowercased()
        return n != datei.lowercased() && n.hasPrefix(stamm) && n.hasSuffix(".sync")
            && (n.contains("conflict") || n.contains("konflikt"))
    }

    /// Kopien neben der Sync-Datei, älteste zuerst.
    static func suchen(neben datei: URL) -> [Konfliktkopie] {
        let werte: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        let alle = (try? FileManager.default.contentsOfDirectory(at: datei.deletingLastPathComponent(),
                                                                includingPropertiesForKeys: werte)) ?? []
        return alle.compactMap { u in
            guard istKopie(u.lastPathComponent, von: datei.lastPathComponent),
                  let w = try? u.resourceValues(forKeys: Set(werte)),
                  let zeit = w.contentModificationDate, let groesse = w.fileSize, groesse > 0,
                  Date().timeIntervalSince(zeit) < hoechstalter else { return nil }
            return Konfliktkopie(url: u, zeit: zeit, groesse: groesse)
        }
        .sorted { $0.zeit < $1.zeit }
    }

    /// Führt eine Kopie mit dem jetzigen Stand zusammen: Je Eintrag gewinnt die zuletzt geänderte Fassung.
    static func einordnen(_ kopie: SyncDocument, in stand: SyncDocument, erzwingen: Bool) -> (SyncDocument, Status) {
        let bekannt = Set(stand.klassen.map(\.id))
        if !erzwingen, kopie.klassen.contains(where: { !$0.geloescht && !bekannt.contains($0.id) }) { return (stand, .fragen) }
        let zusammen = SyncDocument.merge(stand, kopie)
        if Unterschied(stand, zusammen).istLeer, zusammen.einstellungen == stand.einstellungen { return (stand, .nichtsNeues) }
        return (zusammen, .zusammengefuehrt)
    }

    // MARK: Merkliste (nur auf diesem Gerät)

    private static let merker = "v2.konfliktkopien"
    static var gemerkt: [String: Status] {
        get { (UserDefaults.standard.dictionary(forKey: merker) as? [String: String] ?? [:]).compactMapValues { Status(rawValue: $0) } }
        set { UserDefaults.standard.set(newValue.mapValues(\.rawValue), forKey: merker) }
    }
}

/// Abschnitt unter „Sicherungen und Papierkorb“, nur wenn es Konfliktkopien gibt.
struct KonfliktkopienAbschnitt: View {
    @EnvironmentObject private var store: SyncStore
    @State private var loeschenFragen = false

    var body: some View {
        if !store.konfliktkopien.isEmpty {
            Section {
                ForEach(store.konfliktkopien) { k in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(k.zeit.formatted(date: .numeric, time: .shortened)) Uhr")
                            Text(k.status.text).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        if k.status.erledigt {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.salbei).accessibilityHidden(true)
                        } else if k.status != .zurueckgenommen {
                            Button(k.status == .fragen ? "Trotzdem zusammenführen" : "Erneut versuchen") {
                                Task { await store.konfliktkopieErneut(k) }
                            }
                            .buttonStyle(.bordered)
                            .disabled(store.syncLaeuft)
                        }
                    }
                }
                if store.konfliktkopien.contains(where: \.status.erledigt) {
                    Button("Erledigte Kopien löschen", role: .destructive) { loeschenFragen = true }
                        .disabled(store.syncFehler != nil || store.syncLaeuft)
                }
            } header: { Text("Konfliktkopien") } footer: {
                Text("Haben zwei Geräte fast gleichzeitig gespeichert, liegt eine zweite Fassung neben der Sync-Datei. Die App führt beide zusammen, bei jedem Eintrag gilt die neuere Fassung. Vorher legt sie eine Sicherung an.")
            }
            .confirmationDialog("Erledigte Konfliktkopien löschen?", isPresented: $loeschenFragen, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) { Task { await store.konfliktkopienLoeschen() } }
            } message: {
                Text("Ihr Inhalt ist in deinen Daten schon enthalten.")
            }
        }
    }
}
