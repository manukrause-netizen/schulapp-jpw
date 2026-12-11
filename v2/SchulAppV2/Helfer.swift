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

    func proben(klasse: UUID, am tag: Date, ausser id: UUID? = nil) -> [Probe] {
        doc.proben.aktiv.filter { $0.klasse == klasse && Tag.gleich($0.datum, tag) && $0.id != id }
    }

    func proben(klasse: UUID, inWocheVon tag: Date, ausser id: UUID? = nil) -> [Probe] {
        let mo = Tag.montag(tag), sa = Tag.plus(mo, 5)
        return doc.proben.aktiv.filter { $0.klasse == klasse && $0.datum >= mo && $0.datum < sa && $0.id != id }
    }
}

/// Eine Zeile in Probenlisten: eigener Eintrag oder Klassenarbeit aus dem Schulmanager.
struct ProbenZeile: Identifiable {
    let id: String
    let datum: Date
    let titel: String
    let klasse: String
    let detail: String
    let farbe: Color
    let probe: Probe?
}

extension SyncStore {
    /// Eigene Proben und Klassenarbeiten aus dem Schulmanager, nach Datum sortiert.
    /// Mit `klasse` nur die Proben dieser Klasse bzw. die Klassenarbeiten ihres Jahrgangs.
    func probenZeilen(abo: KalenderAbo, klasse: UUID? = nil) -> [ProbenZeile] {
        let eigene = doc.proben.aktiv.filter { klasse == nil || $0.klasse == klasse }.map {
            ProbenZeile(id: $0.id.uuidString, datum: $0.datum, titel: "\($0.art.rawValue) \($0.fach)",
                        klasse: klassenName($0.klasse), detail: $0.thema, farbe: FachFarbe.farbe($0.fach), probe: $0)
        }
        let jg = klasse.flatMap { self.klasse($0)?.jahrgang }
        let sm = abo.klassenarbeiten(jahrgang: jg).map {
            ProbenZeile(id: "sm" + $0.id, datum: Tag.start($0.beginn), titel: $0.titel,
                        klasse: $0.jahrgang.map { "Jgst. \($0)" } ?? "", detail: "Schulmanager", farbe: .red, probe: nil)
        }
        return (eigene + sm).sorted { $0.datum < $1.datum }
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
