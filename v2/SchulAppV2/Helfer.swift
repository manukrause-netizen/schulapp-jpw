import SwiftUI

extension SyncStore {
    var klassen: [Klasse] {
        doc.klassen.aktiv.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func klasse(_ id: UUID) -> Klasse? { doc.klassen.first { $0.id == id } }
    func klassenName(_ id: UUID) -> String { klasse(id)?.name ?? "?" }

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
    /// Mit `jahrgang` nur die Klassenarbeiten dieser Jahrgangsstufe.
    func probenZeilen(abo: KalenderAbo, jahrgang jg: Int? = nil) -> [ProbenZeile] {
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

/// Fachauswahl: immer alle Fächer als eine Liste (Entscheidung 11.12.2026).
struct FachPicker: View {
    let klasse: UUID?
    @Binding var fach: String
    /// Nur Fächer mit Noten (ohne Sprechstunde, Wochenplan, Förderunterricht).
    var nurMitNoten = false

    var body: some View {
        let liste = nurMitNoten ? Faecher.mitNoten : Faecher.alle
        Picker("Fach", selection: $fach) {
            if fach.isEmpty { Text("Bitte wählen").tag("") }
            ForEach(liste, id: \.self) { Text($0).tag($0) }
            if !fach.isEmpty && !liste.contains(fach) { Text(fach).tag(fach) }
        }
        .pickerStyle(.menu)
    }
}

/// Farbe je Fach, damit Stundenplan und Listen schnell lesbar sind.
enum FachFarbe {
    /// Eigene Farben aus den Einstellungen (Fach → Schlüssel aus KalenderFarbe).
    static var eigene: [String: String] = [:]

    static func farbe(_ fach: String) -> Color {
        if let k = eigene[fach] { return KalenderFarbe.farbe(k) }
        return standard(fach)
    }

    static func standard(_ fach: String) -> Color {
        let palette: [Color] = [Palette.blau, Palette.ocker, Palette.salbei, Palette.flieder, Palette.altrosa, Palette.petrol,
                                Palette.indigo, Palette.kupfer, Palette.gruen, Palette.himmel, Palette.terrakotta, Palette.senf]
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
        ("lila", "Lila", .purple), ("pink", "Pink", .pink), ("braun", "Braun", .brown), ("grau", "Grau", .gray),
        ("dunkelrot", "Dunkelrot", rgb(0.62, 0.11, 0.13)), ("koralle", "Koralle", rgb(1.0, 0.45, 0.38)),
        ("rosa", "Rosa", rgb(1.0, 0.68, 0.78)), ("pfirsich", "Pfirsich", rgb(1.0, 0.72, 0.52)),
        ("sand", "Sand", rgb(0.86, 0.76, 0.55)), ("senf", "Senf", rgb(0.80, 0.63, 0.10)),
        ("oliv", "Oliv", rgb(0.50, 0.55, 0.18)), ("hellgruen", "Hellgrün", rgb(0.62, 0.85, 0.35)),
        ("dunkelgruen", "Dunkelgrün", rgb(0.10, 0.45, 0.25)), ("salbei", "Salbei", rgb(0.55, 0.70, 0.58)),
        ("petrol", "Petrol", rgb(0.0, 0.42, 0.47)), ("himmel", "Himmelblau", rgb(0.45, 0.72, 0.95)),
        ("marine", "Marine", rgb(0.10, 0.20, 0.45)), ("lavendel", "Lavendel", rgb(0.70, 0.62, 0.90)),
        ("violett", "Violett", rgb(0.42, 0.18, 0.60)), ("magenta", "Magenta", rgb(0.85, 0.15, 0.60)),
        ("schoko", "Schokobraun", rgb(0.40, 0.25, 0.15)), ("anthrazit", "Anthrazit", rgb(0.25, 0.27, 0.30))
    ]

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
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
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(36), spacing: 10), count: 7), spacing: 10) {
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

/// Eigene Farben für die Schulfächer (gilt auf allen Geräten, liegt in der Sync-Datei).
struct FachFarbenView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State private var farben: [String: String] = [:]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Faecher.alle, id: \.self) { f in
                        HStack {
                            Text(f)
                            Spacer()
                            FarbMenu(schluessel: Binding(get: { farben[f] }, set: { farben[f] = $0 }),
                                     standard: FachFarbe.standard(f))
                        }
                    }
                } footer: {
                    Text("Tippe auf den Farbpunkt, um einem Fach eine eigene Farbe zu geben.")
                }
                Section {
                    Button("Standardfarben wiederherstellen") { farben = [:] }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Fächerfarben")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        store.aendern { d in
                            d.einstellungen.fachFarben = farben.isEmpty ? nil : farben
                            d.einstellungen.geaendert = Date()
                        }
                        dismiss()
                    }
                }
            }
            .onAppear { farben = store.doc.einstellungen.fachFarben ?? [:] }
        }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 460, minHeight: 600, idealHeight: 700)
        #endif
    }
}

/// Weitere Klassen in derselben Stunde (z. B. Sport 8a + 9a), aufklappbar.
/// Mehrfachauswahl der Klassen einer Stunde (z. B. Sport 8a + 9a). Reihenfolge wie in der Klassenliste.
struct KlassenAuswahl: View {
    @EnvironmentObject private var store: SyncStore
    @Binding var klassen: [UUID]
    @State private var offen = false

    var body: some View {
        DisclosureGroup(isExpanded: $offen) {
            ForEach(store.klassen) { k in
                AuswahlZeile(titel: k.name, an: klassen.contains(k.id)) {
                    var neu = Set(klassen)
                    if neu.contains(k.id) { neu.remove(k.id) } else { neu.insert(k.id) }
                    klassen = store.klassen.map(\.id).filter { neu.contains($0) }
                }
            }
        } label: {
            LabeledContent("Klassen") {
                Text(klassen.isEmpty ? "Bitte wählen" : store.klassenNamen(klassen))
                    .foregroundStyle(klassen.isEmpty ? .secondary : .primary)
            }
            #if os(macOS)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation { offen.toggle() } }
            #endif
        }
        .onAppear { if klassen.isEmpty { offen = true } }
    }
}

/// Mehrfachauswahl der Fächer einer Stunde (z. B. Wahlpflicht ES + TE parallel). Reihenfolge wie in der Fächerliste.
struct FaecherAuswahl: View {
    @Binding var faecher: [String]
    @State private var offen = false

    var body: some View {
        DisclosureGroup(isExpanded: $offen) {
            // Gewählte Fächer, die nicht (mehr) in der Liste stehen, trotzdem zeigen.
            ForEach(Faecher.sortiert(Array(Set(Faecher.alle + faecher))), id: \.self) { f in
                AuswahlZeile(titel: f, an: faecher.contains(f)) {
                    var neu = Set(faecher)
                    if neu.contains(f) { neu.remove(f) } else { neu.insert(f) }
                    faecher = Faecher.sortiert(Array(neu))
                }
            }
        } label: {
            LabeledContent("Fächer") {
                Text(faecher.isEmpty ? "Bitte wählen" : faecher.joined(separator: ", "))
                    .foregroundStyle(faecher.isEmpty ? .secondary : .primary)
                    .lineLimit(2)
            }
            #if os(macOS)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation { offen.toggle() } }
            #endif
        }
        .onAppear { if faecher.isEmpty { offen = true } }
    }
}

/// Zeile mit Häkchen für Mehrfachauswahlen (ganze Zeile antippbar).
struct AuswahlZeile: View {
    let titel: String
    let an: Bool
    let umschalten: () -> Void

    var body: some View {
        Button(action: umschalten) {
            HStack {
                Text(titel).foregroundStyle(.primary)
                Spacer()
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(an ? Color.accentColor : Color.secondary)
                    .imageScale(.large)
            }
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}

extension Array {
    /// Element oder nil, wenn der Index nicht existiert.
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}


/// Breite Tabellen (Wochenraster, Notentabellen): passen sie nicht in die Breite (z. B. iPad hochkant mit Seitenleiste),
/// werden sie seitlich verschiebbar, statt aus dem Bild zu laufen oder sich zu überlagern.
struct SeitlichVerschiebbar<Inhalt: View>: View {
    /// Mit Mindestbreite: Der Inhalt passt sich der Fensterbreite an und wird erst darunter seitlich verschiebbar.
    /// Ohne: Er wird verschiebbar, sobald seine natürliche Breite nicht mehr passt.
    var minBreite: CGFloat? = nil
    @ViewBuilder let inhalt: () -> Inhalt

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if let m = minBreite {
                inhalt().frame(minWidth: m, idealWidth: m, maxWidth: .infinity)
            } else {
                inhalt()
            }
            ScrollView(.horizontal) { inhalt().frame(minWidth: minBreite).padding(.bottom, 4) }
        }
    }
}

extension View {
    /// Bereichswahl als Segment: am Mac in der Titelleiste, am iPad als eigene Leiste unter der Navigationsleiste,
    /// damit sie sich nicht mit Titel und Knöpfen überlagert.
    /// `titel`: am iPad als großer Titel direkt über dem Segment (die Navigationsleiste zeigt dann keinen eigenen Titel,
    /// sonst bliebe über dem Segment eine leere Fläche).
    func bereichsWahl<P: View>(titel: String? = nil, @ViewBuilder _ picker: () -> P) -> some View {
        modifier(BereichsWahl(titel: titel, picker: picker()))
    }
}

/// Auswahl der Bereiche eines Moduls oben. Im Ort (neue Struktur) steht der Titel schon im Kopf.
private struct BereichsWahl<P: View>: ViewModifier {
    let titel: String?
    let picker: P
    @Environment(\.imOrt) private var imOrt

    func body(content: Content) -> some View {
        #if os(macOS)
        if imOrt {
            content.safeAreaInset(edge: .top, spacing: 0) {
                picker.fixedSize()
                    .padding(.horizontal, 20).padding(.bottom, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            content.toolbar { ToolbarItem(placement: .principal) { picker.fixedSize() } }
        }
        #else
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { if titel != nil && !imOrt { ToolbarItem(placement: .principal) { Text("") } } }
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    if let titel, !imOrt { Text(titel).font(Stil.aktuell.titel()) }
                    picker.frame(maxWidth: 520)
                }
                .padding(.horizontal, 20).padding(.top, imOrt ? 0 : 4).padding(.bottom, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(imOrt ? AnyShapeStyle(Palette.grund) : AnyShapeStyle(.background))
            }
        #endif
    }
}

/// Schülerliste links, Formular rechts. Bei wenig Platz (iPad hochkant mit Seitenleiste) wird die Liste
/// zu einer Auswahl über dem Formular mit Vor/Zurück, damit das Formular nicht zusammengedrückt wird.
struct ListeMitDetail<Liste: View, Detail: View>: View {
    let schueler: [Schueler]
    @Binding var auswahl: UUID?
    @ViewBuilder let liste: () -> Liste
    @ViewBuilder let detail: () -> Detail

    private var index: Int? { schueler.firstIndex { $0.id == auswahl } }

    private func blaettern(_ d: Int) {
        let i = (index ?? -1) + d
        if schueler.indices.contains(i) { auswahl = schueler[i].id }
    }

    var body: some View {
        GeometryReader { geo in
            if geo.size.width >= 700 {
                HStack(spacing: 0) {
                    liste().frame(width: 240)
                    Divider()
                    detail().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Button { blaettern(-1) } label: { Image(systemName: "chevron.left") }
                            .disabled((index ?? 0) <= 0)
                        Picker("Schüler", selection: $auswahl) {
                            Text("Schüler wählen").tag(UUID?.none)
                            ForEach(schueler) { s in Text("\(s.nachname), \(s.vorname)").tag(Optional(s.id)) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        Button { blaettern(1) } label: { Image(systemName: "chevron.right") }
                            .disabled((index ?? -1) >= schueler.count - 1)
                        Spacer(minLength: 0)
                    }
                    .buttonStyle(.bordered)
                    .padding(.horizontal).padding(.vertical, 6)
                    Divider()
                    detail().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }
}

/// Einheitliches Auswahlmenü (Wunsch Manu): Wert fett in einer hellen Kapsel mit Pfeil nach unten.
/// Statt `.pickerStyle(.menu)` an frei stehenden Pickern (nicht in Formularen) verwenden:
/// `Picker(…) { … }.dropDown(wertText)`. `titel` steht klein davor (z. B. „Fach“).
struct DropDown<P: View>: View {
    let picker: P
    let wert: String
    var titel: String? = nil

    var body: some View {
        Menu {
            picker.pickerStyle(.inline).labelsHidden()
        } label: {
            HStack(spacing: 6) {
                if let titel {
                    Text(titel).foregroundStyle(.secondary)
                }
                Text(wert.isEmpty ? "Bitte wählen" : wert)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.accentColor)
            }
            .font(.subheadline)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Palette.kachel, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityValue(wert)
    }
}

extension View {
    /// Siehe `DropDown`. Nur an einem Picker ohne eigenen `.pickerStyle` verwenden.
    func dropDown(_ wert: String, titel: String? = nil) -> some View {
        DropDown(picker: self, wert: wert, titel: titel)
    }
}


extension View {
    /// iPad: Blatt mit viel Inhalt (Raster, Tabellen) groß statt als kleines Formular öffnen (Wunsch Manu).
    @ViewBuilder func grossesBlatt() -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            self.presentationSizing(.page)
        } else {
            self.presentationDetents([.large])
        }
        #else
        self
        #endif
    }
}
