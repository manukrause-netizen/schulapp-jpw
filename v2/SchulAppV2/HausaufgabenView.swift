import SwiftUI

struct HausaufgabenView: View {
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var byCS = KlassenByCS.shared
    @State private var filter: UUID?
    @State private var bearbeiten: Hausaufgabe?
    @State private var alteZeigen = false
    /// Kachelansicht zum Abhaken; „Übersicht“ = Liste aller Hausaufgaben der Klasse, unabhängig vom Abgabedatum.
    private let ansicht = "kacheln"
    @AppStorage("v2.haUebersicht") private var uebersicht = false
    @AppStorage("v2.haKlasse") private var kachelKlasse = ""
    @Environment(\.imOrt) private var imOrt

    private var klasseFuerKacheln: Klasse? {
        store.klassen.first { $0.id.uuidString == kachelKlasse } ?? filter.flatMap { store.klasse($0) } ?? store.klassen.first
    }

    private var liste: [Hausaufgabe] {
        let k = klasseFuerKacheln?.id
        return store.doc.hausaufgaben.aktiv
            .filter { $0.klasse == k }
            .sorted { $0.faellig > $1.faellig }
    }

    private var gruppen: [(tag: Date, eintraege: [Hausaufgabe])] {
        Dictionary(grouping: liste) { Tag.start($0.faellig) }
            .map { ($0.key, $0.value) }
            .sorted { $0.tag > $1.tag }
    }

    private var auswahl: some View {
        Picker("Anzeige", selection: $uebersicht) {
            Text("Fällig").tag(false)
            Text("Übersicht").tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(maxWidth: 320)
        .padding(.vertical, 10)
    }

    var body: some View {
        Group {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else if !uebersicht, let k = klasseFuerKacheln {
                VStack(spacing: 0) {
                    auswahl
                    HausaufgabenKacheln(klasse: k)
                }
            } else {
                VStack(spacing: 0) {
                auswahl
                List {
                    if liste.isEmpty {
                        ContentUnavailableView("Keine Hausaufgaben", systemImage: "pencil.and.list.clipboard",
                                               description: Text("Mit + trägst du eine Hausaufgabe ein."))
                    }
                    ForEach(gruppen, id: \.tag) { g in
                        Section("fällig \(Tag.relativ(g.tag))") {
                            ForEach(g.eintraege) { h in zeile(h) }
                        }
                    }
                    if let k = klasseFuerKacheln, !byCS.fremdeHausaufgaben(k).isEmpty {
                        Section("Andere Lehrkräfte der Klasse \(k.name)") {
                            ForEach(byCS.fremdeHausaufgaben(k), id: \.ha.id) { e in
                                HStack(alignment: .top, spacing: 10) {
                                    RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(e.ha.fach)).frame(width: 4)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text([e.ha.fach, "fällig " + (Tag.lesen(e.ha.faellig).map(Tag.relativ) ?? e.ha.faellig), e.feed.lehrkraft ?? ""]
                                            .filter { !$0.isEmpty }.joined(separator: " · "))
                                            .font(.caption).foregroundStyle(.secondary)
                                        Text(e.ha.aufgabe)
                                    }
                                    Spacer()
                                    Image(systemName: "lock").foregroundStyle(.tertiary).help("Von einer anderen Lehrkraft, nur lesen")
                                }
                            }
                        }
                    }
                }
                .scrollIndicators(.visible)
                }
            }
        }
        .navigationTitle("Hausaufgaben")
        .toolbar {
            if ansicht == "kacheln" {
                if store.klassen.count > 1 && !imOrt {
                    ToolbarItem {
                        Picker("Klasse", selection: Binding(get: { klasseFuerKacheln?.id.uuidString ?? "" }, set: { kachelKlasse = $0 })) {
                            ForEach(store.klassen) { Text($0.name).tag($0.id.uuidString) }
                        }
                        .dropDown(klasseFuerKacheln?.name ?? "")
                    }
                }
            } else {
                ToolbarItem {
                    Menu {
                        KlassePicker(klasse: $filter, mitAlle: true)
                        Toggle("Ältere anzeigen", isOn: $alteZeigen)
                    } label: { Label("Optionen", systemImage: "ellipsis.circle") }
                }
            }
            ToolbarItem {
                Button { bearbeiten = neue() } label: { Label("Hausaufgabe eintragen", systemImage: "plus") }
                    .disabled(store.klassen.isEmpty)
            }
        }
        .sheet(item: $bearbeiten) { h in
            HausaufgabeBearbeiten(ha: h, istNeu: !store.doc.hausaufgaben.contains { $0.id == h.id })
                .presentationDetents([.large])
        }
    }

    private func neue() -> Hausaufgabe {
        let heute = Tag.start(Date())
        let k = ansicht == "kacheln" ? (klasseFuerKacheln?.id ?? store.klassen.first!.id) : (filter ?? store.klassen.first!.id)
        return Hausaufgabe(klasse: k, fach: "", text: "", gestellt: heute,
                           faellig: Schuljahr.naechsterSchultag(nach: heute))
    }

    private func zeile(_ h: Hausaufgabe) -> some View {
        Button { bearbeiten = h } label: {
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(h.fach)).frame(width: 4)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(store.klassenName(h.klasse)) · \(h.fach)").font(.caption).foregroundStyle(.secondary)
                    Text(h.text)
                }
                Spacer()
                if let v = h.vorgezeigt, let k = store.klasse(h.klasse), let n = k.schueler?.count, n > 0 {
                    Text("\(v.values.filter { $0 }.count)/\(n)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                if h.kontrolliert == true {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Palette.salbei).accessibilityLabel("kontrolliert")
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading) {
            Button(h.kontrolliert == true ? "Nicht kontrolliert" : "Kontrolliert", systemImage: "checkmark.seal") {
                var n = h; n.kontrolliert = !(h.kontrolliert ?? false); store.speichere(n, in: \.hausaufgaben)
            }
            .tint(Palette.salbei)
        }
        .swipeActions {
            Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(h, in: \.hausaufgaben) }
        }
        .contextMenu {
            Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(h, in: \.hausaufgaben) }
        }
    }
}

struct HausaufgabeBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var ha: Hausaufgabe
    let istNeu: Bool
    @State private var klasse: UUID?
    @State private var faelligAngepasst = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    KlassePicker(klasse: $klasse)
                    FachPicker(klasse: klasse, fach: $ha.fach)
                }
                Section("Aufgabe") {
                    TextField("z. B. Buch S. 42 Nr. 3", text: $ha.text, axis: .vertical)
                        .lineLimit(3...8)
                        .labelsHidden()
                }
                Section {
                    DatePicker("Gestellt am", selection: $ha.gestellt, displayedComponents: .date)
                    DatePicker("Fällig am", selection: Binding(get: { ha.faellig }, set: { ha.faellig = $0; faelligAngepasst = true }),
                               displayedComponents: .date)
                    if let k = klasse, !ha.fach.isEmpty,
                       let n = store.naechsteStunde(klasse: k, fach: ha.fach, nach: ha.gestellt) {
                        Button("Nächste \(ha.fach)-Stunde: \(Tag.relativ(n))") { ha.faellig = n; faelligAngepasst = true }
                    }
                    Toggle("Kontrolliert", isOn: Binding(get: { ha.kontrolliert ?? false }, set: { ha.kontrolliert = $0 }))
                } footer: {
                    if !Schuljahr.istSchultag(ha.faellig) {
                        Label("Der Fälligkeitstag ist kein Schultag.", systemImage: "exclamationmark.triangle").foregroundStyle(Palette.kupfer)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Neue Hausaufgabe" : "Hausaufgabe")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        if let klasse { ha.klasse = klasse }
                        ha.gestellt = Tag.start(ha.gestellt)
                        ha.faellig = Tag.start(ha.faellig)
                        store.speichere(ha, in: \.hausaufgaben)
                        dismiss()
                    }
                    .disabled(klasse == nil || ha.fach.isEmpty || ha.text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { klasse = ha.klasse }
            .onChange(of: ha.fach) { _, fach in
                // Bei neuen Hausaufgaben automatisch die nächste Stunde des Fachs als Fälligkeit vorschlagen.
                guard istNeu, !faelligAngepasst, let k = klasse,
                      let n = store.naechsteStunde(klasse: k, fach: fach, nach: ha.gestellt) else { return }
                ha.faellig = n
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 520, minHeight: 600, idealHeight: 640)
        #endif
    }
}

/// Startansicht Hausaufgaben: Schülerkacheln der Klasse.
/// „Fällig“: Hausaufgaben des letzten Fälligkeitstags; „Übersicht“: alle Hausaufgaben der Klasse.
/// Großer Kreis = alle vorgezeigt, kleine Kreise = einzelne Hausaufgaben.
/// Wer bis zum Ende des Fälligkeitstags nicht vorgezeigt hat, bekommt automatisch „Hausaufgabe vergessen“.
struct HausaufgabenKacheln: View {
    @EnvironmentObject private var store: SyncStore
    let klasse: Klasse
    /// Oben gewählte Hausaufgaben; nil = Standard (die des letzten Fälligkeitstags).
    @State private var gewaehlt: Set<UUID>?

    /// Hausaufgaben des letzten Fälligkeitstags bis heute (höchstens eine Woche zurück).
    private var faellige: [Hausaufgabe] {
        let heute = Tag.start(Date())
        let alle = store.doc.hausaufgaben.aktiv.filter { $0.klasse == klasse.id && Tag.start($0.faellig) <= heute && $0.faellig >= Tag.plus(heute, -7) }
        guard let tag = alle.map({ Tag.start($0.faellig) }).max() else { return [] }
        return alle.filter { Tag.gleich($0.faellig, tag) }.sorted { ($0.fach, $0.text) < ($1.fach, $1.text) }
    }

    /// Alle Hausaufgaben der Klasse, die schon fällig sind oder heute fällig werden – neueste zuerst.
    private var auswaehlbar: [Hausaufgabe] {
        let heute = Tag.start(Date())
        return store.doc.hausaufgaben.aktiv
            .filter { $0.klasse == klasse.id && Tag.start($0.faellig) <= heute }
            .sorted { ($0.faellig, $1.fach) > ($1.faellig, $0.fach) }
    }

    /// Hausaufgaben, die gerade abgehakt werden.
    private var aktive: [Hausaufgabe] {
        guard let g = gewaehlt else { return faellige }
        return auswaehlbar.filter { g.contains($0.id) }.sorted { ($0.faellig, $0.fach) < ($1.faellig, $1.fach) }
    }

    private func umschalten(_ h: Hausaufgabe) {
        var g = gewaehlt ?? Set(faellige.map(\.id))
        if g.contains(h.id) { g.remove(h.id) } else { g.insert(h.id) }
        withAnimation(.snappy) { gewaehlt = g }
    }

    var body: some View {
        let has = aktive
        let kinder = klasse.schuelerSortiert
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !auswaehlbar.isEmpty { auswahlLeiste(has) }
                if kinder.isEmpty {
                    ContentUnavailableView("Noch keine Schüler", systemImage: "person.crop.circle.badge.plus",
                                           description: Text("Trage die Schülerinnen und Schüler unter Klassen → \(klasse.name) ein."))
                        .padding(.top, 40)
                } else if has.isEmpty {
                    Text(auswaehlbar.isEmpty ? "Noch keine fälligen Hausaufgaben. Mit + trägst du eine ein."
                         : "Wähle oben die Hausaufgaben, die du kontrollieren willst.")
                        .font(.subheadline).foregroundStyle(.secondary)
                } else {
                    leiste(has, kinder)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 210, maximum: 320), spacing: 12)], spacing: 12) {
                    ForEach(kinder) { s in
                        SchuelerKachel(s: s, kontrollen: has)
                            .onTapGesture { if !has.isEmpty { store.alleUmschalten(has.map(\.id), s.id) } }
                    }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .onAppear { store.vergesseneNachtragen() }
        .onChange(of: klasse.id) { gewaehlt = nil }
    }

    /// Oben: alle fälligen Hausaufgaben (auch vergangene) zum An- und Abwählen.
    private func auswahlLeiste(_ has: [Hausaufgabe]) -> some View {
        let ids = Set(has.map(\.id))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Kontrollieren · mehrere möglich").font(.headline)
                Spacer()
                if gewaehlt != nil {
                    Button("Zuletzt fällige") { withAnimation(.snappy) { gewaehlt = nil } }
                        .font(.subheadline)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(auswaehlbar.prefix(60)) { h in
                        let an = ids.contains(h.id)
                        Button { umschalten(h) } label: {
                            HStack(spacing: 6) {
                                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(an ? Color.accentColor : Color.secondary)
                                Text(Tag.relativ(h.faellig)).foregroundStyle(.secondary)
                                Text(h.fach).fontWeight(.semibold).foregroundStyle(FachFarbe.farbe(h.fach))
                                Text(h.text).lineLimit(1)
                            }
                            .font(.subheadline)
                            .frame(maxWidth: 320, alignment: .leading)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Capsule().fill(an ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.05)))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(an ? .isSelected : [])
                    }
                }
            }
        }
    }

    private func leiste(_ has: [Hausaufgabe], _ kinder: [Schueler]) -> some View {
        let fertig = kinder.filter { s in has.allSatisfy { $0.vorgezeigt?[s.id.uuidString] == true } }.count
        return HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(has) { h in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(h.fach)).frame(width: 3, height: 14)
                        Text(h.fach).font(.subheadline.weight(.semibold))
                        Text(h.text).font(.subheadline).lineLimit(1)
                        Text("· fällig \(Tag.relativ(h.faellig))").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(fertig) / \(kinder.count)").font(.title2.weight(.semibold).monospacedDigit())
                Text("vollständig").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.kachel))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
    }
}
