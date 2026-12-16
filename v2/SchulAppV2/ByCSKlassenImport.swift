import SwiftUI

// Klasse aus einer ByCS-Klassengruppe anlegen (Wunsch Manu 16.12.2026):
// Klassengruppe im ByCS-Verzeichnis suchen, Mitglieder laden, Lehrkräfte abwählen, übernehmen.
// Übernommen werden nur Namen und die ByCS-Konto-ID; weitere Angaben kommen danach aus Dateien (Excel, PDF, CSV).

struct ByCSKlassenImport: View {
    @Environment(\.dismiss) private var dismiss
    /// Klassenname (aus der Gruppe abgeleitet) und gewählte Schüler.
    let uebernehmen: (String, [Schueler]) -> Void

    @State private var suche = ""
    @State private var gruppen: [DrivePerson] = []
    /// Ohne Klassengruppe: einzeln gesuchte Schüler (Klassenname von Hand).
    @State private var einzeln: [Schueler] = []
    @State private var einzelKlasse = ""
    @State private var sucht = false
    @State private var fehler: String?
    @State private var gruppe: DrivePerson?
    @State private var mitglieder: [Schueler] = []
    @State private var aus: Set<UUID> = []
    @State private var laedt = false

    /// „Klasse 7a“, „7a (2026/27)“, „JPW-7a“ → „7a“
    static func klassenName(_ gruppe: String) -> String {
        var rest = gruppe[...]
        while let r = rest.range(of: #"\b\d{1,2}\s?[a-zA-Z]{0,2}\d?\b"#, options: .regularExpression) {
            if let z = Int(rest[r].prefix { $0.isNumber }), (5...10).contains(z) {
                return rest[r].replacingOccurrences(of: " ", with: "")
            }
            rest = rest[r.upperBound...]
        }
        return gruppe.trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        NavigationStack {
            List {
                if let gruppe {
                    mitgliederListe(gruppe)
                } else {
                    gruppenSuche
                }
            }
            .navigationTitle(gruppe?.name ?? "Klasse aus ByCS")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                if gruppe == nil && !einzeln.isEmpty {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("\(einzeln.count) übernehmen") {
                            uebernehmen(einzelKlasse.trimmingCharacters(in: .whitespaces), einzeln)
                            dismiss()
                        }
                    }
                }
                if let gruppe {
                    ToolbarItem(placement: .confirmationAction) {
                        let n = mitglieder.filter { !aus.contains($0.id) }
                        Button("\(n.count) übernehmen") {
                            uebernehmen(Self.klassenName(gruppe.name), n)
                            dismiss()
                        }
                        .disabled(n.isEmpty)
                    }
                }
            }
            .task(id: suche) { await suchen() }
            .onAppear { DriveBrowser.shared.ladeStart() }
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 600, minHeight: 560, idealHeight: 700)
        #endif
    }

    @ViewBuilder private var gruppenSuche: some View {
        Section {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Klassengruppe oder Name", text: $suche)
                    .autocorrectionDisabled()
                if sucht { ProgressView().controlSize(.small) }
            }
            if let fehler { Text(fehler).foregroundStyle(Palette.terrakotta) }
            else if !suche.trimmingCharacters(in: .whitespaces).isEmpty && !sucht && gruppen.isEmpty {
                Text("Keine Gruppe gefunden.").foregroundStyle(.secondary)
            }
            ForEach(gruppen.filter { !$0.gruppe }) { p in
                HStack {
                    Image(systemName: "person.fill").foregroundStyle(.secondary)
                    Text(p.name)
                    Spacer()
                    if einzeln.contains(where: { $0.bycs == p.id }) {
                        Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                    } else {
                        Button("Hinzufügen") { einzeln.append(Schueler.ausByCS(p.name, id: p.id)) }.buttonStyle(.borderless)
                    }
                }
            }
            ForEach(gruppen.filter(\.gruppe)) { g in
                Button { Task { await laden(g) } } label: {
                    HStack {
                        Image(systemName: "person.3.fill").foregroundStyle(.secondary)
                        Text(g.name)
                        Spacer()
                        if laedt { ProgressView().controlSize(.small) }
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(laedt)
            }
        } header: {
            Text("In ByCS suchen")
        } footer: {
            Text("Gibt es eine Klassengruppe, übernimmst du alle Mitglieder auf einmal. Sonst Schüler einzeln nach Namen suchen und hinzufügen. Übernommen werden nur die Namen (Anmeldung wie im Modul ByCS-Drive). Geburtsdatum, Adresse, Religion usw. liest du danach mit „Aus Dateien einlesen …“ ein.")
        }
        if !einzeln.isEmpty {
            Section("Ausgewählt (\(einzeln.count))") {
                TextField("Name der Klasse, z. B. 7a", text: $einzelKlasse)
                ForEach(SchuelerImport.sortiert(einzeln)) { s in
                    HStack(spacing: 10) {
                        Button { einzeln.removeAll { $0.id == s.id } } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(Palette.terrakotta)
                        }
                        .buttonStyle(.borderless)
                        Text(s.name)
                    }
                }
            }
        }
    }

    @ViewBuilder private func mitgliederListe(_ g: DrivePerson) -> some View {
        Section {
            ForEach(mitglieder) { s in
                Toggle(isOn: Binding(get: { !aus.contains(s.id) },
                                     set: { if $0 { aus.remove(s.id) } else { aus.insert(s.id) } })) {
                    Text(s.name)
                }
            }
        } header: {
            Text("\(mitglieder.count) Mitglieder · Klasse „\(Self.klassenName(g.name))“")
        } footer: {
            Text("Lehrkräfte und andere Erwachsene in der Gruppe bitte ausschalten.")
        }
        Section {
            Button("Andere Gruppe wählen") { gruppe = nil; mitglieder = []; aus = [] }
        }
    }

    private func suchen() async {
        let t = suche.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { gruppen = []; fehler = nil; return }
        try? await Task.sleep(nanoseconds: 350_000_000)
        guard !Task.isCancelled else { return }
        sucht = true
        defer { sucht = false }
        do {
            let r = try await DriveAPI.suche(t)
            guard !Task.isCancelled else { return }
            gruppen = r
            fehler = nil
        } catch { fehler = error.localizedDescription }
    }

    private func laden(_ g: DrivePerson) async {
        laedt = true
        defer { laedt = false }
        do {
            mitglieder = SchuelerImport.sortiert(try await DriveAPI.mitglieder(gruppe: g.id).map { Schueler.ausByCS($0.name, id: $0.id) })
            aus = []
            gruppe = g
            fehler = nil
        } catch { fehler = error.localizedDescription }
    }
}
