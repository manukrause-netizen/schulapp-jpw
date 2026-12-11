import SwiftUI

extension SyncStore {
    var klassen: [Klasse] {
        doc.klassen.aktiv.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func klasse(_ id: UUID) -> Klasse? { doc.klassen.first { $0.id == id } }
    func klassenName(_ id: UUID) -> String { klasse(id)?.name ?? "?" }

    /// Stunden laut Stundenplan an einem Tag (leer an Wochenenden und in den Ferien).
    func stunden(am tag: Date) -> [PlanStunde] {
        guard Schuljahr.istSchultag(tag) else { return [] }
        let wd = Tag.wochentag(tag)
        return doc.planStunden.aktiv.filter { $0.wochentag == wd }.sorted { $0.stunde < $1.stunde }
    }

    /// Nächster Tag nach `tag`, an dem die Klasse dieses Fach laut Stundenplan hat.
    func naechsteStunde(klasse: UUID, fach: String, nach tag: Date) -> Date? {
        let tage = Set(doc.planStunden.aktiv.filter { $0.klasse == klasse && $0.fach == fach }.map(\.wochentag))
        guard !tage.isEmpty else { return nil }
        var d = Tag.plus(tag, 1)
        for _ in 0..<70 {
            if Schuljahr.istSchultag(d), tage.contains(Tag.wochentag(d)) { return d }
            d = Tag.plus(d, 1)
        }
        return nil
    }

}

/// Eine Klassenarbeit aus dem Schulmanager. Proben werden nur im Schulmanager eingetragen
/// (Entscheidung 11.12.2026), damit kein Termin dort fehlt.
struct ProbenZeile: Identifiable {
    let id: String
    let datum: Date
    let titel: String
    let klasse: String
    let detail: String
    let farbe: Color
    var mehrereAmTag = false
}

extension SyncStore {
    /// Klassenarbeiten aus dem Schulmanager, nach Datum sortiert.
    /// Mit `klasse` nur die Klassenarbeiten ihres Jahrgangs.
    func probenZeilen(abo: KalenderAbo, klasse: UUID? = nil) -> [ProbenZeile] {
        let jg = klasse.flatMap { self.klasse($0)?.jahrgang }
        let alle = abo.klassenarbeiten(jahrgang: jg)
        return alle.map { e in
            let gleich = alle.filter { $0.jahrgang == e.jahrgang && Tag.gleich($0.beginn, e.beginn) }.count
            return ProbenZeile(id: "sm" + e.id, datum: Tag.start(e.beginn), titel: e.titel,
                               klasse: e.jahrgang.map { "Jgst. \($0)" } ?? "",
                               detail: e.ganztags ? "" : e.beginn.formatted(date: .omitted, time: .shortened),
                               farbe: .red, mehrereAmTag: e.jahrgang != nil && gleich > 1)
        }.sorted { $0.datum < $1.datum }
    }
}

/// Auswahl der Klasse als Dropdown (Projektvorgabe: Auswahlmenüs immer als Dropdown).
struct KlassePicker: View {
    @EnvironmentObject private var store: SyncStore
    @Binding var klasse: UUID?
    var mitAlle = false

    var body: some View {
        Picker("Klasse", selection: $klasse) {
            if mitAlle { Text("Alle Klassen").tag(UUID?.none) }
            else if klasse == nil { Text("Bitte wählen").tag(UUID?.none) }
            ForEach(store.klassen) { Text($0.name).tag(UUID?.some($0.id)) }
        }
        .pickerStyle(.menu)
    }
}

struct FachPicker: View {
    @EnvironmentObject private var store: SyncStore
    let klasse: UUID?
    @Binding var fach: String

    private var faecher: [String] {
        let f = klasse.flatMap { store.klasse($0)?.faecher } ?? []
        return f.isEmpty ? Faecher.alle : f
    }

    var body: some View {
        Picker("Fach", selection: $fach) {
            if fach.isEmpty { Text("Bitte wählen").tag("") }
            ForEach(faecher, id: \.self) { Text($0).tag($0) }
        }
        .pickerStyle(.menu)
        .onChange(of: klasse) { _, _ in
            if faecher.count == 1 { fach = faecher[0] }
            else if !faecher.contains(fach) { fach = "" }
        }
    }
}

/// Farbe je Fach, damit Stundenplan und Listen schnell lesbar sind.
enum FachFarbe {
    static func farbe(_ fach: String) -> Color {
        let palette: [Color] = [.blue, .orange, .green, .purple, .pink, .teal, .indigo, .brown, .mint, .cyan, .red, .yellow]
        let i = Faecher.alle.firstIndex(of: fach) ?? fach.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[i % palette.count]
    }
}

/// Hinweis, wenn noch keine Klassen angelegt sind.
struct KeineKlassenHinweis: View {
    var body: some View {
        ContentUnavailableView("Noch keine Klassen", systemImage: "person.3",
                               description: Text("Lege zuerst unter Einstellungen → Klassen deine Klassen an."))
    }
}

/// Farben, die man den Kalendern geben kann (wie im Apple-Kalender).
enum KalenderFarbe {
    static let alle: [(schluessel: String, name: String, farbe: Color)] = [
        ("rot", "Rot", .red), ("orange", "Orange", .orange), ("gelb", "Gelb", .yellow),
        ("gruen", "Grün", .green), ("mint", "Mint", .mint), ("tuerkis", "Türkis", .teal),
        ("cyan", "Hellblau", .cyan), ("blau", "Blau", .blue), ("indigo", "Indigo", .indigo),
        ("lila", "Lila", .purple), ("pink", "Pink", .pink), ("braun", "Braun", .brown), ("grau", "Grau", .gray)
    ]
    /// Reihenfolge für neue Kategorien (ohne Rot, das ist für Klassenarbeiten).
    static let reihe = ["orange", "blau", "lila", "tuerkis", "pink", "gelb", "indigo", "braun", "mint", "cyan", "grau", "gruen"]

    static func farbe(_ schluessel: String?, standard: Color = .orange) -> Color {
        alle.first { $0.schluessel == schluessel }?.farbe ?? standard
    }
}

/// Farbauswahl: farbiger Punkt, ein Tipp öffnet die Farbpalette (iPad und Mac gleich).
struct FarbMenu: View {
    @Binding var schluessel: String?
    var standard: Color = .orange
    @State private var offen = false

    var body: some View {
        Button { offen = true } label: {
            Circle().fill(KalenderFarbe.farbe(schluessel, standard: standard))
                .frame(width: 22, height: 22)
                .overlay(Circle().stroke(Color.primary.opacity(0.15)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Farbe wählen")
        .popover(isPresented: $offen) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(36), spacing: 10), count: 5), spacing: 10) {
                ForEach(KalenderFarbe.alle, id: \.schluessel) { f in
                    Button {
                        schluessel = f.schluessel
                        offen = false
                    } label: {
                        Circle().fill(f.farbe).frame(width: 32, height: 32)
                            .overlay {
                                if schluessel == f.schluessel {
                                    Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help(f.name)
                    .accessibilityLabel(f.name)
                }
            }
            .padding(14)
            .presentationCompactAdaptation(.popover)
        }
    }
}
