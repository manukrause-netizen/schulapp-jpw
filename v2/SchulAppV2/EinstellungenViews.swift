import SwiftUI
import UniformTypeIdentifiers

// MARK: - Klassen

struct KlassenView: View {
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var byCS = KlassenByCS.shared
    @State private var bearbeiten: Klasse?
    @State private var byCSKlasse: Klasse?
    @State private var ausByCS = false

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
                Button { ausByCS = false; bearbeiten = k } label: {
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
            Menu {
                Button("Aus ByCS …", systemImage: "person.3.sequence") { ausByCS = true; bearbeiten = Klasse(name: "") }
                Button("Leere Klasse", systemImage: "plus.circle") { ausByCS = false; bearbeiten = Klasse(name: "") }
            } label: { Label("Klasse hinzufügen", systemImage: "plus.circle") }
        }
        .safeAreaInset(edge: .bottom) {
            if let m = byCS.meldung {
                Text(m).font(.callout).padding(10).frame(maxWidth: .infinity).background(.bar)
            }
        }
        .sheet(item: $bearbeiten) { k in
            KlasseBearbeitenView(klasse: k, byCSStart: ausByCS) { store.speichere($0, in: \.klassen) }
        }
        .sheet(item: $byCSKlasse) { k in KlasseByCSView(klasseID: k.id) }
    }
}

struct KlasseBearbeitenView: View {
    @Environment(\.dismiss) private var dismiss
    @State var klasse: Klasse
    var byCSStart = false
    let fertig: (Klasse) -> Void
    @State private var byCSImport = false
    @State private var vorname = ""
    @State private var nachname = ""
    @State private var einfuegen = false
    @State private var text = ""
    @State private var dateiWaehlen = false
    @State private var meldung: String?
    @State private var listeLoeschen = false
    @State private var schuelerBearbeiten: Schueler?
    @State private var vorschau: ImportDaten?

    struct ImportDaten: Identifiable {
        let id = UUID()
        let ergebnis: SchuelerImport.Ergebnis
        var dateien = 1
        var hinweise: [String] = []
    }

    /// Fügt Namen hinzu; Personen, die schon in der Klasse sind (auch bei abweichender Schreibweise),
    /// bekommen nur fehlende Angaben ergänzt.
    private func uebernehmen(_ neu: [Schueler]) -> Int {
        var liste = klasse.schueler ?? []
        var n = 0
        for s in neu {
            if let i = liste.firstIndex(where: { s.bycs != nil && $0.bycs == s.bycs }) ?? SchuelerImport.passend(s, in: liste) {
                var a = liste[i]
                SchuelerImport.ergaenze(&a, mit: s)
                if a != liste[i] { liste[i] = a; n += 1 }
            } else {
                liste.append(s); n += 1
            }
        }
        klasse.schueler = liste
        return n
    }

    /// Liest eine oder mehrere Dateien und zeigt alles zusammen in einer Vorschau.
    private func einlesen(_ urls: [URL]) {
        var ergebnisse: [SchuelerImport.Ergebnis] = [], hinweise: [String] = []
        for url in urls {
            let zugriff = url.startAccessingSecurityScopedResource()
            defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
            do {
                let e = SchuelerImport.lesen(try DateiLeser.text(aus: url))
                if e.schueler.isEmpty { hinweise.append("\(url.lastPathComponent): keine Namen gefunden") } else { ergebnisse.append(e) }
            } catch {
                hinweise.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        guard !ergebnisse.isEmpty else {
            meldung = hinweise.isEmpty ? "In der Datei wurden keine Namen gefunden." : hinweise.joined(separator: "\n")
            return
        }
        vorschau = ImportDaten(ergebnis: SchuelerImport.zusammenfuehren(ergebnisse), dateien: ergebnisse.count, hinweise: hinweise)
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
                        Button("Aus ByCS übernehmen (Klassengruppe oder einzeln) …") { byCSImport = true }
                        Button("Liste einfügen …") { einfuegen = true }
                        Button("Aus Dateien einlesen …") { dateiWaehlen = true }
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
                         : "Namen aus ByCS übernehmen (Klassengruppe oder einzeln gesucht), von Hand eintragen oder eine Liste einfügen. Danach eine oder mehrere Dateien einlesen (Excel, PDF oder CSV): Die Spalten werden an der Kopfzeile erkannt und die Angaben den Namen in der Klasse zugeordnet, du siehst vorher eine Vorschau. Tippe auf einen Namen für Geburtsdatum, Kontakt, Adresse und Besonderheiten. Alles liegt verschlüsselt in deiner Sync-Datei.")
                }
            }
            .formStyle(.grouped)
            .sheet(item: $vorschau) { v in
                SchuelerImportVorschau(ergebnis: v.ergebnis, vorhanden: klasse.schueler ?? [], dateien: v.dateien,
                                       hinweise: v.hinweise) { neu in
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
            .fileImporter(isPresented: $dateiWaehlen, allowedContentTypes: DateiLeser.typen, allowsMultipleSelection: true) { r in
                if case .success(let urls) = r, !urls.isEmpty { einlesen(urls) }
            }
            .sheet(isPresented: $byCSImport) {
                ByCSKlassenImport { name, neu in
                    if klasse.name.trimmingCharacters(in: .whitespaces).isEmpty { klasse.name = name }
                    let n = uebernehmen(neu)
                    meldung = "\(n) Schüler aus ByCS übernommen. Weitere Angaben jetzt mit „Aus Dateien einlesen …“ ergänzen."
                }
            }
            .task {
                guard byCSStart else { return }
                try? await Task.sleep(nanoseconds: 400_000_000)
                byCSImport = true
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

// MARK: - ByCS-Drive & Abgleich

/// Einstellungen → ByCS-Drive & Abgleich (aufgeräumt 19.12.): Abgleich, ByCS-Anmeldung, Schülerheft.
/// Ordner wechseln steht ganz unten unter „Nur bei Problemen“.
struct SyncEinstellungenView: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @State private var neuFragen = false
    @State private var driveAngemeldet: Bool?
    @State private var driveOffen = false
    @State private var spacesOffen = false

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: store.syncFehler != nil ? "exclamationmark.icloud.fill" : "checkmark.icloud.fill")
                        .font(.title2)
                        .foregroundStyle(store.syncFehler != nil ? Palette.terrakotta : Palette.salbei)
                    VStack(alignment: .leading, spacing: 2) {
                        if let f = store.syncFehler {
                            Text("Abgleich hat nicht geklappt").font(.headline)
                            Text(f).font(.caption).foregroundStyle(.secondary)
                        } else if let d = store.letzterSync {
                            Text("Alles abgeglichen").font(.headline)
                            Text("Zuletzt \(d, format: .dateTime.day().month().hour().minute()) Uhr").font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text("Noch nicht abgeglichen").font(.headline)
                        }
                    }
                }
                .padding(.vertical, 4)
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
            } header: {
                Text("Abgleich mit deinen anderen Geräten")
            } footer: {
                Text("Läuft von selbst beim Start, nach Änderungen und alle 5 Minuten. Ordner: \(store.ordnerName ?? "–")")
            }

            Section {
                HStack {
                    switch driveAngemeldet {
                    case .some(true):
                        Label("Angemeldet", systemImage: "checkmark.circle.fill").foregroundStyle(Palette.salbei)
                    case .some(false):
                        Label("Nicht angemeldet", systemImage: "xmark.circle").foregroundStyle(Palette.terrakotta)
                    case .none:
                        ProgressView().controlSize(.small)
                    }
                    Spacer()
                    Button(driveAngemeldet == true ? "ByCS-Drive öffnen" : "Jetzt anmelden …") { driveOffen = true }
                        .buttonStyle(.bordered)
                }
            } header: {
                Text("Anmeldung im ByCS-Drive")
            } footer: {
                Text("Brauchst du für Klassen aus ByCS, das Schülerheft, Austeilen und Korrigieren.")
            }

            Section {
                Button("Schüler-Spaces anlegen …", systemImage: "person.badge.plus") { spacesOffen = true }
                    .disabled(driveAngemeldet != true)
            } header: {
                Text("Austeilen und Korrigieren")
            } footer: {
                Text("Jeder Schüler bekommt einen eigenen Space „Klasse – Name“. Dorthin teilst du aus, dort korrigierst du.")
            }

            SchuelerAppEinstellungenView()

            Section {
                Button("Anderen Speicherort oder anderes Sync-Passwort wählen …") { neuFragen = true }
            } header: {
                Text("Nur bei Problemen")
            } footer: {
                Text("Nur nötig, wenn du den Ordner im ByCS-Drive verschoben hast oder das Passwort auf einem anderen Gerät geändert wurde. Deine Daten auf diesem Gerät bleiben erhalten.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("ByCS-Drive & Abgleich")
        #if os(macOS)
        .sheet(isPresented: $spacesOffen) { SchuelerSpacesView() }
        #else
        .fullScreenCover(isPresented: $spacesOffen) { SchuelerSpacesView() }
        #endif
        .task { driveAngemeldet = await DriveBrowser.shared.token() != nil }
        .sheet(isPresented: $driveOffen, onDismiss: {
            Task { driveAngemeldet = await DriveBrowser.shared.token() != nil }
        }) {
            NavigationStack {
                DriveView()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { driveOffen = false } } }
                    #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                    #endif
            }
            .environmentObject(store)
            .environmentObject(abo)
            #if os(macOS)
            .frame(minWidth: 820, minHeight: 620)
            #endif
        }
        .confirmationDialog("Ordner oder Sync-Passwort neu wählen?", isPresented: $neuFragen, titleVisibility: .visible) {
            Button("Ja, neu wählen") { store.neuEinrichten() }
        } message: {
            Text("Du kommst zurück zum Schritt „Sync-Passwort“. Deine Daten auf diesem Gerät bleiben erhalten und werden mit dem gewählten Ordner zusammengeführt.")
        }
    }
}

// MARK: - Sicherheit

/// Einstellungen → Sicherheit: App-Sperre und Sync-Passwort.
struct SicherheitEinstellungenView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var passwortAendern = false

    var body: some View {
        Form {
            Section {
                AppSperreEinstellungen()
            } header: {
                Text("App-Sperre")
            } footer: {
                Text("Lehrerpult sperrt sich, wenn du die App verlässt oder das Gerät sperrst. Öffnen mit Face ID, Touch ID oder Code.")
            }
            Section {
                Button("Sync-Passwort ändern …", systemImage: "key") { passwortAendern = true }
                if store.passwortZuKurz {
                    Label("Dein Sync-Passwort ist kürzer als \(SyncStore.passwortMindestlaenge) Zeichen. Bitte ändere es.",
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Palette.terrakotta)
                }
            } header: {
                Text("Sync-Passwort")
            } footer: {
                Text("Alle Daten werden mit AES-256 verschlüsselt, bevor sie ins ByCS-Drive gelangen. Der Schlüssel entsteht aus deinem Sync-Passwort und verlässt dieses Gerät nicht. Erstellte PDFs werden beim Sperren und beim Start der App gelöscht; zum Aufheben bitte „Teilen“ bzw. „Sichern“ verwenden.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Sicherheit")
        .sheet(isPresented: $passwortAendern) { PasswortAendernView() }
    }
}

/// Sync-Passwort ändern: Die Sync-Datei wird mit dem neuen Passwort neu verschlüsselt.
struct PasswortAendernView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State private var alt = ""
    @State private var neu = ""
    @State private var wiederholung = ""
    @State private var laeuft = false
    @State private var fehler: String?

    private var ok: Bool {
        !alt.isEmpty && neu.count >= SyncStore.passwortMindestlaenge && neu == wiederholung && neu != alt
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Bisheriges Sync-Passwort", text: $alt)
                }
                Section {
                    SecureField("Neues Sync-Passwort (mind. \(SyncStore.passwortMindestlaenge) Zeichen)", text: $neu)
                    SecureField("Neues Sync-Passwort wiederholen", text: $wiederholung)
                } footer: {
                    Text("Tipp: ein Satz aus mehreren Wörtern ist sicher und gut zu merken. Danach auf dem anderen Gerät unter Einstellungen → ByCS-Drive & Abgleich → „Anderen Ordner oder anderes Sync-Passwort wählen …“ antippen und das neue Passwort eingeben. Ohne Passwort lassen sich die Daten nicht wiederherstellen, bitte sicher aufbewahren (z. B. ausgedruckt im Dienstzimmer).")
                }
                if let fehler {
                    Label(fehler, systemImage: "exclamationmark.triangle").foregroundStyle(Palette.terrakotta)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Sync-Passwort ändern")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() }.disabled(laeuft) }
                ToolbarItem(placement: .confirmationAction) {
                    if laeuft { ProgressView() } else {
                        Button("Ändern") {
                            laeuft = true
                            fehler = nil
                            Task {
                                do {
                                    try await store.passwortAendern(alt: alt, neu: neu)
                                    dismiss()
                                } catch {
                                    fehler = error.localizedDescription
                                }
                                laeuft = false
                            }
                        }
                        .disabled(!ok)
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 360)
        #endif
    }
}
