import SwiftUI

struct ProbenView: View {
    /// Monatsansicht des Schulmanager-Kalenders, dort werden Klassenarbeiten eingetragen.
    static let smKalender = URL(string: "https://login.schulmanager-online.de/#/modules/calendar/overview?view=dayGridMonth")!

    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    /// Gewählte Jahrgangsstufe (0 = alle abonnierten); gilt auch für die Karte auf „Heute“.
    @AppStorage("v2.probenJahrgang") private var filterWert = 0
    private var filter: Int? { filterWert == 0 ? nil : filterWert }
    @Environment(\.openURL) private var openURL
    @State private var vergangeneZeigen = false
    @State private var aboZeigen = false

    /// Jahrgangsstufen der abonnierten Klassenarbeiten-Kategorien.
    private var jahrgaenge: [Int] {
        Array(Set(store.doc.einstellungen.aktiveAbos.compactMap(\.jahrgang))).sorted()
    }

    private var liste: [ProbenZeile] {
        let heute = Tag.start(Date())
        // Standard: die letzten 14 Tage (abgeblendet) und alles Kommende.
        return store.probenZeilen(abo: abo, jahrgang: filter).filter { vergangeneZeigen || $0.datum >= Tag.plus(heute, -14) }
    }

    var body: some View {
        List {
            if !store.doc.einstellungen.aktiveAbos.contains(where: \.istProbe) {
                Section {
                    Button { aboZeigen = true } label: {
                        Label("Klassenarbeiten aus dem Schulmanager einbinden …", systemImage: "link")
                    }
                } footer: {
                    Text("Füge dort die Liste „Adressen für das Abonnement“ aus dem Schulmanager ein und lass die Kategorien „… Klassenarbeiten“ eingeschaltet.")
                }
            }
            if liste.isEmpty {
                ContentUnavailableView("Keine Probentermine", systemImage: "doc.text.magnifyingglass",
                                       description: Text("Klassenarbeiten trägst du im Schulmanager ein. Sie erscheinen dann hier automatisch, und zwar für die Jahrgangsstufen, die im Kalender unter „Einstellungen“ eingeschaltet sind."))
            }
            ForEach(liste) { z in zeile(z) }
        }
        .refreshable { await abo.laden(store.doc.einstellungen.aktiveAbos, erzwingen: true) }
        .navigationTitle("Probentermine")
        .toolbar {
            ToolbarItem {
                Menu {
                    Picker("Jahrgangsstufe", selection: $filterWert) {
                        Text("Alle abonnierten").tag(0)
                        ForEach(jahrgaenge, id: \.self) { Text("Jahrgangsstufe \($0)").tag($0) }
                    }
                    .pickerStyle(.menu)
                    Toggle("Ganzes Schuljahr anzeigen", isOn: $vergangeneZeigen)
                } label: { Label("Optionen", systemImage: "ellipsis.circle") }
            }
            ToolbarItem {
                Button {
                    openURL(Self.smKalender)
                } label: { Label("Im Schulmanager-Kalender eintragen", systemImage: "square.and.pencil") }
                .help("Klassenarbeiten werden nur im Schulmanager eingetragen.")
            }
        }
        .sheet(isPresented: $aboZeigen) { KalenderAboView() }
        .task { await abo.laden(store.doc.einstellungen.aktiveAbos) }
    }

    private func zeile(_ z: ProbenZeile) -> some View {
        Button { openURL(Self.smKalender) } label: {
            HStack(spacing: 12) {
                VStack {
                    Text(z.datum.formatted(.dateTime.day())).font(.title2.bold())
                    Text(z.datum.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "de_DE")))).font(.caption)
                }
                .frame(width: 48)
                .foregroundStyle(z.farbe)
                VStack(alignment: .leading, spacing: 2) {
                    Text(z.titel).font(.headline)
                    Text([z.klasse, Tag.relativ(z.datum), z.detail].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if z.mehrereAmTag {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        .help("An diesem Tag stehen im Jahrgang mehrere Klassenarbeiten.")
                }
            }
            .contentShape(Rectangle())
            .opacity(z.datum < Tag.start(Date()) ? 0.45 : 1)
        }
        .buttonStyle(.plain)
    }
}

