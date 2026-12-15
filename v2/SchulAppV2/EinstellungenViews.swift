import SwiftUI
import UniformTypeIdentifiers

// MARK: - Klassen

struct KlassenView: View {
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var byCS = KlassenByCS.shared
    @State private var bearbeiten: Klasse?
    @State private var byCSKlasse: Klasse?

    private var klassen: [Klasse] {
        store.doc.klassen.aktiv.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        List {
            if klassen.isEmpty {
                ContentUnavailableView("Noch keine Klassen", systemImage: "person.3",
                                       description: Text("Lege deine Klassen mit ihren Schülerinnen und Schülern an. Sie werden in allen Modulen verwendet."))
            }
            ForEach(klassen) { k in
                Button { bearbeiten = k } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(k.name).font(.headline)
                            if k.klassenleitung == true {
                                Text("Klassenleitung").font(.caption2.weight(.semibold)).padding(.horizontal, 6).padding(.vertical, 1)
                                    .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                            }
                        }
                        Text("\(k.schueler?.count ?? 0) Schülerinnen und Schüler"
                             + (k.quelle != nil ? " · aus ByCS (Klassenleitung \(k.klassenleitungName ?? "–"))" : ""))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .trailing) {
                    Button { byCSKlasse = k } label: {
                        Label("ByCS", systemImage: k.quelle != nil || byCS.lehrerSpaces[k.name.trimmingCharacters(in: .whitespaces)] != nil
                              ? "person.3.sequence.fill" : "person.3.sequence")
                    }
                    .buttonStyle(.bordered)
                    .help("Klasse im ByCS-Drive: anlegen, Lehrkräfte einladen")
                }
                .contextMenu {
                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(k, in: \.klassen) }
                }
                .swipeActions {
                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(k, in: \.klassen) }
                }
            }
        }
        .navigationTitle("Klassen")
        .toolbar {
            Button {
                Task { await byCS.abgleichen(store) }
            } label: { Label("Klassen aus ByCS holen", systemImage: "arrow.down.circle") }
                .disabled(byCS.laeuft)
                .help("Klassen übernehmen, in die dich eine Klassenleitung eingeladen hat")
            Button { bearbeiten = Klasse(name: "") } label: { Label("Klasse hinzufügen", systemImage: "plus") }
        }
        .safeAreaInset(edge: .bottom) {
            if let m = byCS.meldung {
                Text(m).font(.callout).padding(10).frame(maxWidth: .infinity).background(.bar)
            }
        }
        .sheet(item: $bearbeiten) { k in
            KlasseBearbeitenView(klasse: k) { store.speichere($0, in: \.klassen) }
        }
        .sheet(item: $byCSKlasse) { k in KlasseByCSView(klasseID: k.id) }
    }
}

struct KlasseBearbeitenView: View {
    @Environment(\.dismiss) private var dismiss
    @State var klasse: Klasse
    let fertig: (Klasse) -> Void
    @State private var vorname = ""
    @State private var nachname = ""
    @State private var einfuegen = false
    @State private var text = ""
    @State private var dateiWaehlen = false
    @State private var meldung: String?
    @State private var listeLoeschen = false
    @State private var schuelerBearbeiten: Schueler?
    @State private var vorschau: ImportDaten?

    struct ImportDaten: Identifiable { let id = UUID(); let ergebnis: SchuelerImport.Ergebnis }

    /// Fügt Namen hinzu und überspringt Personen, die schon in der Klasse sind.
    private func uebernehmen(_ neu: [Schueler]) -> Int {
        var liste = klasse.schueler ?? []
        var n = 0
        for s in neu {
            if let i = liste.firstIndex(where: { $0.vorname == s.vorname && $0.nachname == s.nachname }) {
                // Schon vorhanden: nur fehlende Angaben ergänzen, nichts überschreiben.
                var a = liste[i]
                func leer(_ x: String?) -> Bool { (x ?? "").trimmingCharacters(in: .whitespaces).isEmpty }
                if a.geburtsdatum == nil { a.geburtsdatum = s.geburtsdatum }
                if leer(a.geschlecht) { a.geschlecht = s.geschlecht }
                for (g, f) in s.faecherWahl ?? [:] where a.faecherWahl?[g] == nil { a.faecherWahl = (a.faecherWahl ?? [:]).merging([g: f]) { x, _ in x } }
                if leer(a.telefon1) { a.telefon1 = s.telefon1 }
                if leer(a.telefon2) { a.telefon2 = s.telefon2 }
                if leer(a.strasse) && leer(a.plz) && leer(a.ort) {
                    a.strasse = s.strasse; a.hausnummer = s.hausnummer; a.plz = s.plz; a.ort = s.ort
                }
                if a != liste[i] { liste[i] = a; n += 1 }
            } else {
                liste.append(s); n += 1
            }
        }
        klasse.schueler = liste
        return n
    }

    private func einlesen(_ url: URL) {
        let zugriff = url.startAccessingSecurityScopedResource()
        defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
        let text: String
        do { text = try DateiLeser.text(aus: url) } catch { meldung = error.localizedDescription; return }
        let e = SchuelerImport.lesen(text)
        if e.schueler.isEmpty { meldung = "In der Datei wurden keine Namen gefunden." } else { vorschau = ImportDaten(ergebnis: e) }
    }

    private func hinzufuegen() {
        let v = vorname.trimmingCharacters(in: .whitespaces), n = nachname.trimmingCharacters(in: .whitespaces)
        guard !v.isEmpty || !n.isEmpty else { return }
        klasse.schueler = (klasse.schueler ?? []) + [Schueler(vorname: v, nachname: n)]
        vorname = ""; nachname = ""
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name, z. B. 7a", text: $klasse.name)
                Toggle("Ich bin Klassenleitung", isOn: Binding(get: { klasse.klassenleitung == true },
                                                                set: { klasse.klassenleitung = $0 ? true : nil }))
                Section {
                    NavigationLink {
                        KlassenFaecherAuswahl(klasse: $klasse)
                    } label: {
                        LabeledContent("Fächer der Klasse", value: klasse.faecher.isEmpty ? "keine gewählt" : "\(klasse.faecher.count)")
                    }
                    NavigationLink {
                        KlassenFaecherWahlView(klasse: $klasse)
                    } label: {
                        Text("Fächerwahl der Schüler (Religion, Wahlpflicht, Kunst/Musik)")
                    }
                    .disabled((klasse.schueler ?? []).isEmpty)
                } header: {
                    Text("Fächer")
                }
                Section {
                    ForEach(klasse.schuelerSortiert) { s in
                        HStack {
                            Button { schuelerBearbeiten = s } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(s.name)
                                    if !s.kurzinfo.isEmpty {
                                        Text(s.kurzinfo.joined(separator: " · ")).font(.caption).foregroundStyle(Palette.kupfer)
                                    }
                                    if !s.faecherKurz.isEmpty {
                                        Text(s.faecherKurz).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Button(role: .destructive) { klasse.schueler?.removeAll { $0.id == s.id } } label: {
                                Image(systemName: "minus.circle.fill").foregroundStyle(Palette.terrakotta)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("\(s.name) entfernen")
                        }
                            .swipeActions {
                                Button("Entfernen", systemImage: "trash", role: .destructive) {
                                    klasse.schueler?.removeAll { $0.id == s.id }
                                }
                            }
                            .contextMenu {
                                Button("Entfernen", systemImage: "trash", role: .destructive) {
                                    klasse.schueler?.removeAll { $0.id == s.id }
                                }
                            }
                    }
                    HStack {
                        TextField("Vorname", text: $vorname)
                        TextField("Nachname", text: $nachname).onSubmit(hinzufuegen)
                        Button { hinzufuegen() } label: { Image(systemName: "plus.circle.fill") }
                            .buttonStyle(.borderless)
                            .disabled(vorname.isEmpty && nachname.isEmpty)
                    }
                    if einfuegen {
                        TextEditor(text: $text).frame(minHeight: 120).font(.callout)
                        Button("Prüfen und übernehmen …") {
                            let e = SchuelerImport.lesen(text)
                            if e.schueler.isEmpty { meldung = "Keine Namen erkannt." } else { vorschau = ImportDaten(ergebnis: e) }
                        }
                        .disabled(text.isEmpty)
                    } else {
                        Button("Liste einfügen …") { einfuegen = true }
                        Button("Aus Datei einlesen …") { dateiWaehlen = true }
                    }
                    if let meldung { Text(meldung).font(.callout).foregroundStyle(.secondary) }
                    if !(klasse.schueler ?? []).isEmpty {
                        Button("Ganze Schülerliste löschen …", role: .destructive) { listeLoeschen = true }
                    }
                } header: {
                    Text("Schülerinnen und Schüler (\(klasse.schueler?.count ?? 0))")
                } footer: {
                    Text(einfuegen
                         ? "Eine Person pro Zeile oder eine Tabelle mit Kopfzeile (z. B. Nachname, Vorname, Geschlecht, Geburtsdatum, Straße, PLZ, Ort, Telefon) aus Excel kopieren."
                         : "Einzeln eintragen, eine Liste einfügen oder eine Datei einlesen (Excel, PDF oder CSV; die Spalten werden an der Kopfzeile erkannt, du siehst vorher eine Vorschau). Tippe auf einen Namen für Geburtsdatum, Kontakt, Adresse und Besonderheiten. Alles liegt verschlüsselt in deiner Sync-Datei.")
                }
            }
            .formStyle(.grouped)
            .sheet(item: $vorschau) { v in
                SchuelerImportVorschau(ergebnis: v.ergebnis, vorhanden: klasse.schueler ?? []) { neu in
                    let n = uebernehmen(neu)
                    meldung = "\(n) Schüler übernommen oder ergänzt."
                    text = ""; einfuegen = false
                }
            }
            .sheet(item: $schuelerBearbeiten) { sch in
                SchuelerBearbeiten(s: sch, klassenFaecher: klasse.faecher) { neu in
                    if let i = klasse.schueler?.firstIndex(where: { $0.id == neu.id }) { klasse.schueler?[i] = neu }
                }
            }
            .confirmationDialog("Ganze Schülerliste löschen?", isPresented: $listeLoeschen, titleVisibility: .visible) {
                Button("Alle \(klasse.schueler?.count ?? 0) Namen löschen", role: .destructive) {
                    klasse.schueler = []
                    meldung = nil
                }
            } message: {
                Text("Mit „Abbrechen“ oben links kannst du das noch rückgängig machen, solange du nicht auf „Fertig“ tippst.")
            }
            .fileImporter(isPresented: $dateiWaehlen, allowedContentTypes: DateiLeser.typen) { r in
                if case .success(let url) = r { einlesen(url) }
            }
            .navigationTitle(klasse.name.isEmpty ? "Neue Klasse" : klasse.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        klasse.name = klasse.name.trimmingCharacters(in: .whitespaces)
                        fertig(klasse)
                        dismiss()
                    }
                    .disabled(klasse.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 640)
        #endif
    }
}

// MARK: - Sync

struct SyncEinstellungenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var neuFragen = false

    var body: some View {
        Form {
            Section("ByCS-Drive") {
                LabeledContent("Ordner", value: store.ordnerName ?? "–")
                LabeledContent("Zuletzt abgeglichen") {
                    if let d = store.letzterSync {
                        Text(d, format: .dateTime.day().month().hour().minute())
                    } else {
                        Text("noch nie")
                    }
                }
                if let f = store.syncFehler {
                    Label(f, systemImage: "exclamationmark.triangle").foregroundStyle(Palette.terrakotta)
                }
                Button {
                    Task { await store.sync() }
                } label: {
                    HStack {
                        Label("Jetzt abgleichen", systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        if store.syncLaeuft { ProgressView().controlSize(.small) }
                    }
                }
                .disabled(store.syncLaeuft)
            }
            SchuelerAppEinstellungenView()
            Section {
                Button("Anderen Ordner oder anderes Sync-Passwort …") { neuFragen = true }
            } footer: {
                Text("Die Daten bleiben dabei auf diesem Gerät erhalten und werden mit dem neuen Ordner zusammengeführt.")
            }
            Section("Datenschutz") {
                Text("Alle Daten werden mit AES-256 verschlüsselt, bevor sie ins ByCS-Drive gelangen. Der Schlüssel entsteht aus deinem Sync-Passwort und verlässt dieses Gerät nicht.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Sync")
        .confirmationDialog("Sync neu einrichten?", isPresented: $neuFragen) {
            Button("Neu einrichten") { store.neuEinrichten() }
        }
    }
}
