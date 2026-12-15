import SwiftUI

struct ProbenView: View {
    /// Monatsansicht des Schulmanager-Kalenders, dort werden Klassenarbeiten eingetragen.
    static let smKalender = URL(string: "https://login.schulmanager-online.de/#/modules/calendar/overview?view=dayGridMonth")!

    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @ObservedObject private var byCS = KlassenByCS.shared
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
        // Dazu Probentermine, die andere Lehrkräfte der eigenen Klassen selbst eingetragen haben (Klassen über ByCS).
        let fremde = store.klassen.flatMap { k in
            byCS.fremdeProben(k).compactMap { e -> ProbenZeile? in
                guard let d = Tag.lesen(e.probe.datum) else { return nil }
                return ProbenZeile(id: "f" + e.probe.id, datum: d, titel: [e.probe.fach, e.probe.thema].filter { !$0.isEmpty }.joined(separator: ": "),
                                   klasse: k.name, detail: e.feed.lehrkraft ?? "", farbe: .purple)
            }
        }
        return (store.probenZeilen(abo: abo, jahrgang: filter) + fremde).sorted { $0.datum < $1.datum }
            .filter { vergangeneZeigen || $0.datum >= Tag.plus(heute, -14) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if !store.doc.einstellungen.aktiveAbos.contains(where: \.istProbe) {
                    VStack(alignment: .leading, spacing: 6) {
                        Button { aboZeigen = true } label: {
                            Label("Klassenarbeiten aus dem Schulmanager einbinden …", systemImage: "link")
                        }
                        Text("Füge dort die Liste „Adressen für das Abonnement“ aus dem Schulmanager ein und lass die Kategorien „… Klassenarbeiten“ eingeschaltet.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.background.secondary))
                }
                if liste.isEmpty {
                    ContentUnavailableView("Keine Probentermine", systemImage: "doc.text.magnifyingglass",
                                           description: Text("Klassenarbeiten trägst du im Schulmanager ein. Sie erscheinen dann hier automatisch, und zwar für die Jahrgangsstufen, die im Kalender unter „Einstellungen“ eingeschaltet sind."))
                        .padding(.top, 40)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 12)], spacing: 12) {
                    ForEach(liste) { z in kachel(z) }
                }
            }
            .padding()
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

    private func kachel(_ z: ProbenZeile) -> some View {
        let vorbei = z.datum < Tag.start(Date())
        return Button { openURL(Self.smKalender) } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Text(z.datum.formatted(.dateTime.day())).font(.title2.bold())
                        Text(z.datum.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "de_DE")))).font(.caption)
                    }
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(z.farbe.opacity(0.9)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(z.titel).font(.headline).lineLimit(2)
                        if !z.klasse.isEmpty { Text(z.klasse).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                    }
                    Spacer(minLength: 0)
                    if z.mehrereAmTag {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.kupfer)
                            .help("An diesem Tag stehen im Jahrgang mehrere Klassenarbeiten.")
                    }
                }
                Spacer(minLength: 0)
                Text([Tag.relativ(z.datum), z.detail].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.background.secondary))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(z.mehrereAmTag && !vorbei ? Palette.kupfer.opacity(0.6) : Color.clear, lineWidth: 1.5))
            .contentShape(Rectangle())
            .opacity(vorbei ? 0.45 : 1)
        }
        .buttonStyle(.plain)
    }
}
