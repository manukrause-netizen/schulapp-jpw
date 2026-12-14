import SwiftUI

// Kacheln der Startseite „Heute“, die mehr als eine Liste sind.

/// Schnell eine Beobachtung zu einem Schüler eintragen. Der Eintrag landet im Modul Schüler
/// (Beobachtungen bzw. Notizen). Läuft gerade eine Stunde, sind Klasse und Fach vorausgewählt.
struct SchnelleBeobachtungKachel: View {
    @EnvironmentObject private var store: SyncStore
    /// Zuletzt gewählte Klasse (gilt auf diesem Gerät).
    @AppStorage("v2.heuteBeobKlasse") private var gespeicherteKlasse = ""
    /// In dieser Sitzung von Hand gewählte Klasse (hat Vorrang vor der laufenden Stunde).
    @State private var gewaehlteKlasse: UUID?
    @State private var schuelerID: UUID?
    @State private var art: SchuelerEintrag.Art = .arbeitsverhalten
    @State private var text = ""
    @State private var bestaetigung: String?
    @FocusState private var textAktiv: Bool
    @Environment(\.kachelGroesse) private var groesse
    let jetzt: Date

    static let arten: [SchuelerEintrag.Art] = [.arbeitsverhalten, .sozialverhalten, .notiz]

    /// Die Stunde, die gerade läuft (nicht ausgefallen).
    private var laufendeStunde: Unterricht? {
        let min = Tag.minutenSeitMitternacht(jetzt)
        return store.unterricht(am: Tag.start(jetzt)).first {
            let z = Schuljahr.stunden[$0.stunde]
            return !$0.ausgefallen && z.beginn <= min && min < z.ende
        }
    }

    private var klasse: Klasse? {
        if let g = gewaehlteKlasse, let k = store.klasse(g), !k.geloescht { return k }
        if let s = laufendeStunde, let k = store.klasse(s.klasse) { return k }
        return store.klassen.first { $0.id.uuidString == gespeicherteKlasse } ?? store.klassen.first
    }

    /// Fach der laufenden Stunde, wenn sie zur gewählten Klasse gehört.
    private var fach: String {
        guard let s = laufendeStunde, let k = klasse, s.alleKlassen.contains(k.id) else { return "" }
        // Mehrere Fächer (z. B. ES / TE): das Fach, das der gewählte Schüler belegt.
        if s.alleFaecher.count > 1, let sid = schuelerID,
           let sch = k.schueler?.first(where: { $0.id == sid }),
           let f = s.alleFaecher.first(where: { sch.belegt($0) }) { return f }
        return s.fach
    }

    private var bereit: Bool {
        schuelerID != nil && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        if store.klassen.isEmpty {
            Text("Lege zuerst unter „Klassen“ eine Klasse mit Schülern an.").foregroundStyle(.secondary)
        } else if let k = klasse {
            if groesse == .klein {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        klassenWahl(k)
                        Picker("Schüler", selection: $schuelerID) {
                            Text("Schüler wählen").tag(UUID?.none)
                            ForEach(k.schuelerSortiert) { s in
                                Text("\(s.nachname), \(s.vorname)").tag(UUID?.some(s.id))
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }
                    formular(k)
                }
            } else if groesse == .breit {
                // Breit: Schüler links zum Antippen, Eingabe rechts.
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        klassenWahl(k)
                        schuelerRaster(k)
                    }
                    .frame(maxWidth: .infinity)
                    VStack(alignment: .leading, spacing: 10) { formular(k) }
                        .frame(maxWidth: .infinity)
                }
            } else {
                // Hoch/Groß: Eingabe oben, alle Schüler darunter zum Antippen.
                VStack(alignment: .leading, spacing: 10) {
                    klassenWahl(k)
                    formular(k)
                    Divider()
                    schuelerRaster(k)
                }
            }
        }
    }

    private func klassenWahl(_ k: Klasse) -> some View {
        Picker("Klasse", selection: Binding(get: { k.id }, set: { neu in
            gewaehlteKlasse = neu
            gespeicherteKlasse = neu.uuidString
            schuelerID = nil
        })) {
            ForEach(store.klassen) { Text($0.name).tag($0.id) }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize()
    }

    /// Alle Schüler als Knöpfe (Vorname, Nachname abgekürzt); der gewählte ist hervorgehoben.
    private func schuelerRaster(_ k: Klasse) -> some View {
        // Kein LazyVGrid: In den Kacheln (eigenes Layout) misst es seine Höhe unzuverlässig, Kacheln überlappten dann.
        KachelRaster(minBreite: groesse == .gross ? 120 : 100, abstand: 6) {
            ForEach(k.schuelerSortiert) { s in
                let gewaehlt = schuelerID == s.id
                Button { schuelerID = gewaehlt ? nil : s.id } label: {
                    Text("\(s.vorname) \(s.nachname.prefix(1)).")
                        .font(.callout).lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .padding(.horizontal, 4)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(gewaehlt ? Color.accentColor : Color.secondary.opacity(0.12)))
                        .foregroundStyle(gewaehlt ? Color.white : Color.primary)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(gewaehlt ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private func formular(_ k: Klasse) -> some View {
        Picker("Art", selection: $art) {
            ForEach(Self.arten, id: \.self) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.menu)

        if groesse != .klein, let sid = schuelerID, let s = k.schueler?.first(where: { $0.id == sid }) {
            Text("\(s.vorname) \(s.nachname)").font(.headline)
        }

        TextField(platzhalter, text: $text, axis: .vertical)
            .lineLimit(groesse.istHoch ? 3...8 : 2...4)
            .textFieldStyle(.roundedBorder)
            .focused($textAktiv)

        HStack {
            if let bestaetigung {
                Label(bestaetigung, systemImage: "checkmark.circle.fill")
                    .font(.callout).foregroundStyle(Palette.salbei).lineLimit(1)
            } else if !fach.isEmpty {
                Text("Fach: \(fach)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Eintragen", systemImage: "plus") { eintragen(in: k) }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!bereit)
        }
    }

    private var platzhalter: String {
        switch art {
        case .sozialverhalten: return "z. B. hilfsbereit, Konflikt in der Pause …"
        case .notiz: return "Notiz"
        default: return "z. B. arbeitet konzentriert, braucht viele Hilfen …"
        }
    }

    private func eintragen(in k: Klasse) {
        guard let sid = schuelerID, let s = k.schueler?.first(where: { $0.id == sid }) else { return }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        store.speichere(SchuelerEintrag(klasse: k.id, schueler: sid, art: art, datum: Tag.start(Date()), fach: fach, text: t),
                        in: \.schuelerEintraege)
        text = ""
        schuelerID = nil
        textAktiv = false
        let meldung = "Eingetragen bei \(s.vorname)"
        withAnimation { bestaetigung = meldung }
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if bestaetigung == meldung { withAnimation { bestaetigung = nil } }
        }
    }
}

/// Hausaufgaben, die heute fällig sind (mit Stand der Kontrolle), und die bis zum nächsten Schultag.
struct HausaufgabenHeuteKachel: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.modulOeffnen) private var modulOeffnen
    @AppStorage("v2.haKlasse") private var haKlasse = ""
    @Environment(\.kachelGroesse) private var groesse
    let heute: Date

    var body: some View {
        let morgen = Schuljahr.naechsterSchultag(nach: heute)
        let aktiv = store.doc.hausaufgaben.aktiv
        let heuteFaellig = aktiv.filter { Tag.gleich($0.faellig, heute) }.sorted(by: sortierung)
        let spaeter = aktiv.filter { $0.faellig > heute && $0.faellig <= morgen }.sorted(by: sortierung)
        if heuteFaellig.isEmpty && spaeter.isEmpty {
            Text("Heute und \(Tag.relativ(morgen)) ist nichts fällig.").foregroundStyle(.secondary)
        } else if groesse.istBreit {
            // Breit/Groß: heute und nächster Schultag nebeneinander.
            HStack(alignment: .top, spacing: 16) {
                spalte("Heute fällig", heuteFaellig, mitStand: true, leer: "Heute ist nichts fällig.")
                spalte("Fällig \(Tag.relativ(morgen))", spaeter, mitStand: false, leer: "Nichts fällig.")
            }
        } else if groesse == .hoch {
            VStack(alignment: .leading, spacing: 8) {
                spalte("Heute fällig", heuteFaellig, mitStand: true, leer: "Heute ist nichts fällig.")
                spalte("Fällig \(Tag.relativ(morgen))", spaeter, mitStand: false, leer: "Nichts fällig.").padding(.top, 4)
            }
        } else {
            // Klein: was heute fällig ist; sonst das für den nächsten Schultag.
            let zeigen = heuteFaellig.isEmpty ? spaeter : heuteFaellig
            VStack(alignment: .leading, spacing: 8) {
                Text(heuteFaellig.isEmpty ? "Fällig \(Tag.relativ(morgen))" : "Heute fällig").font(.subheadline.bold())
                ForEach(zeigen.prefix(groesse.listenZeilen)) { zeile($0, mitStand: !heuteFaellig.isEmpty) }
                WeitereHinweis(anzahl: max(0, zeigen.count - groesse.listenZeilen) + (heuteFaellig.isEmpty ? 0 : spaeter.count)) {
                    modulOeffnen(.hausaufgaben)
                }
            }
        }
    }

    private func spalte(_ titel: String, _ ha: [Hausaufgabe], mitStand: Bool, leer: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(titel).font(.subheadline.bold())
            if ha.isEmpty { Text(leer).font(.callout).foregroundStyle(.secondary) }
            ForEach(ha) { zeile($0, mitStand: mitStand) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sortierung(_ a: Hausaufgabe, _ b: Hausaufgabe) -> Bool {
        let ka = store.klassenName(a.klasse), kb = store.klassenName(b.klasse)
        return ka == kb ? a.fach < b.fach : ka.localizedStandardCompare(kb) == .orderedAscending
    }

    private func zeile(_ h: Hausaufgabe, mitStand: Bool) -> some View {
        Button {
            haKlasse = h.klasse.uuidString
            modulOeffnen(.hausaufgaben)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(h.fach)).frame(width: 4, height: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(store.klassenName(h.klasse)) · \(h.fach)").font(.caption).foregroundStyle(.secondary)
                    Text(h.text).lineLimit(groesse == .klein ? 1 : (groesse.istHoch ? 4 : 2))
                }
                Spacer()
                if mitStand, let k = store.klasse(h.klasse) {
                    let gesamt = k.schueler?.count ?? 0
                    let vorgezeigt = (k.schueler ?? []).filter { h.vorgezeigt?[$0.id.uuidString] == true }.count
                    if gesamt > 0 {
                        Text("\(vorgezeigt)/\(gesamt)")
                            .font(.caption.bold().monospacedDigit())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill((vorgezeigt == gesamt ? Palette.salbei : Color.accentColor).opacity(0.15)))
                            .help("\(vorgezeigt) von \(gesamt) vorgezeigt")
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Offene Abhaklisten (nicht archiviert, noch nicht alle abgehakt). Antippen öffnet die Liste zum Abhaken.
struct OffeneListenKachel: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.kachelGroesse) private var groesse
    @Environment(\.kachelFarbe) private var farbe
    @Environment(\.modulOeffnen) private var modulOeffnen
    @State private var offen: Liste?

    var body: some View {
        let listen = store.doc.listen.aktiv
            .filter { !($0.archiviert ?? false) && stand($0).fertig < stand($0).gesamt }
            .sorted { $0.erstellt > $1.erstellt }
        VStack(alignment: .leading, spacing: 8) {
            if listen.isEmpty { Text("Keine offenen Listen.").foregroundStyle(.secondary) }
            ForEach(listen.prefix(groesse.listenZeilen)) { l in
                let st = stand(l)
                Button { offen = l } label: {
                    HStack(spacing: 12) {
                        FortschrittsRing(wert: st.gesamt > 0 ? Double(st.fertig) / Double(st.gesamt) : 0, farbe: farbe)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text("\(st.fertig)").font(.title3.weight(.semibold)).monospacedDigit()
                                Text("/ \(st.gesamt)").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                            }
                            Text(l.titel).font(.subheadline).lineLimit(1)
                            Text(store.klassenName(l.klasse)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            WeitereHinweis(anzahl: listen.count - groesse.listenZeilen) { modulOeffnen(.listen) }
        }
        .sheet(item: $offen) { l in
            NavigationStack {
                ListeDetail(id: l.id)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { offen = nil } } }
            }
            #if os(macOS)
            .frame(minWidth: 480, minHeight: 560)
            #endif
        }
    }

    private func stand(_ l: Liste) -> (fertig: Int, gesamt: Int) {
        let s = store.klasse(l.klasse)?.schueler ?? []
        return (s.filter { l.haken[$0.id.uuidString] == true }.count, s.count)
    }
}

/// Belehrungen, die jetzt im Schuljahr anstehen und in der eigenen Klasse noch fehlen,
/// sowie offene Nachbelehrungen. Antippen öffnet die Belehrung zum Eintragen.
struct BelehrungenKachel: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.kachelGroesse) private var groesse
    @State private var auswahl: Auswahl?

    struct Auswahl: Identifiable {
        let belehrung: Belehrung
        let klasse: Klasse
        var id: String { belehrung.id.uuidString + klasse.id.uuidString }
    }

    private var klassen: [Klasse] {
        store.doc.klassen.aktiv.filter { $0.klassenleitung == true }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if klassen.isEmpty {
                Text("Nur für die eigene Klasse: unter Klassen „Ich bin Klassenleitung“ einschalten.").foregroundStyle(.secondary)
            }
            ForEach(klassen) { k in
                let liste = store.belehrungsListe
                let faellig = liste.filter { $0.zr != .ganzjaehrig && $0.zr.jetzt && store.belehrungsEintraege(klasse: k.id, belehrung: $0.id).isEmpty }
                let nach = liste.compactMap { b -> (belehrung: Belehrung, offen: Int)? in
                    let n = store.belehrungsEintraege(klasse: k.id, belehrung: b.id).reduce(0) { $0 + $1.offen.count }
                    return n > 0 ? (b, n) : nil
                }
                if klassen.count > 1 { Text(k.name).font(.subheadline.bold()) }
                if faellig.isEmpty && nach.isEmpty {
                    Label("Alles erledigt, was gerade ansteht.", systemImage: "checkmark.circle").foregroundStyle(Palette.salbei)
                }
                ForEach(faellig) { b in
                    zeile(b.titel, detail: b.zr.zeit, symbol: b.zr.symbol, farbe: .accentColor) { auswahl = .init(belehrung: b, klasse: k) }
                }
                ForEach(nach, id: \.belehrung.id) { p in
                    zeile(p.belehrung.titel, detail: "\(p.offen) Nachbelehrung\(p.offen == 1 ? "" : "en") offen",
                          symbol: "person.badge.clock", farbe: Palette.kupfer) {
                        auswahl = .init(belehrung: p.belehrung, klasse: k)
                    }
                }
            }
        }
        .sheet(item: $auswahl) { a in BelehrungDetail(belehrung: a.belehrung, klasse: a.klasse) }
    }

    private func zeile(_ titel: String, detail: String, symbol: String, farbe: Color, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            HStack(spacing: 10) {
                Image(systemName: symbol).foregroundStyle(farbe).frame(width: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(titel).lineLimit(groesse == .klein ? 1 : 2)
                    if groesse != .klein { Text(detail).font(.caption).foregroundStyle(.secondary) }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Selbst benannte Direktlinks (voreingestellt: ByCS Dashboard, Schulmanager, Authega).
/// Gilt auf allen Geräten (Sync-Datei). Bleistift: Links umbenennen, ändern, hinzufügen, löschen, sortieren.
struct DirektlinksKachel: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.openURL) private var openURL
    @State private var bearbeiten = false

    private var links: [Direktlink] { store.doc.einstellungen.direktlinks ?? Direktlink.standard }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if links.isEmpty { Text("Keine Direktlinks.").foregroundStyle(.secondary) }
            KachelRaster(minBreite: 130, abstand: 8) {
                ForEach(links) { l in
                    Button { if let u = l.adresse { openURL(u) } } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.up.forward.app").foregroundStyle(Color.accentColor)
                            Text(l.name.isEmpty ? (l.adresse?.host() ?? l.url) : l.name)
                                .lineLimit(2).multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.secondary.opacity(0.12)))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(l.adresse == nil)
                    .help(l.url)
                }
            }
            Button("Links bearbeiten", systemImage: "pencil") { bearbeiten = true }
                .font(.callout)
                .buttonStyle(.borderless)
        }
        .sheet(isPresented: $bearbeiten) {
            DirektlinksBearbeiten(links: links) { neu in
                store.aendern { d in
                    d.einstellungen.direktlinks = neu
                    d.einstellungen.geaendert = Date()
                }
            }
        }
    }
}

struct DirektlinksBearbeiten: View {
    @Environment(\.dismiss) private var dismiss
    @State var links: [Direktlink]
    let speichern: ([Direktlink]) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach($links) { $l in
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("Name, z. B. Schulmanager", text: $l.name)
                                .font(.headline)
                            TextField("Adresse, z. B. https://…", text: $l.url)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .autocorrectionDisabled()
                                #if os(iOS)
                                .textInputAutocapitalization(.never)
                                .keyboardType(.URL)
                                #endif
                        }
                        .padding(.vertical, 4)
                        .contextMenu {
                            Button("Löschen", systemImage: "trash", role: .destructive) { links.removeAll { $0.id == l.id } }
                        }
                    }
                    .onDelete { links.remove(atOffsets: $0) }
                    .onMove { links.move(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    Text("Ziehen am Griff: Reihenfolge ändern. Wischen oder Rechtsklick: löschen. Gilt auf allen deinen Geräten.")
                }
                Section {
                    Button("Link hinzufügen", systemImage: "plus") { links.append(Direktlink(name: "", url: "https://")) }
                    Button("Voreinstellung wiederherstellen", systemImage: "arrow.counterclockwise") { links = Direktlink.standard }
                }
            }
            #if os(iOS)
            .environment(\.editMode, .constant(.active))
            #endif
            .navigationTitle("Direktlinks")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        // Leere Einträge weglassen.
                        speichern(links.filter { !$0.url.trimmingCharacters(in: .whitespaces).isEmpty && $0.url != "https://" })
                        dismiss()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 420)
        #endif
    }
}

// MARK: - Darstellung und Raster

/// Darstellung des Kachelinhalts. Auf „Heute“ richten sich die Kacheln nach ihrem Inhalt
/// (Entscheidung Manu 14.12.: keine wählbaren Größen) und nutzen `.hoch` = ausführlich.
/// Die übrigen Fälle bleiben für kompakte Darstellungen (z. B. spätere Widgets).
enum KachelGroesse: String, CaseIterable, Identifiable {
    case klein, breit, hoch, gross
    var id: String { rawValue }
    /// Zwei Spalten nebeneinander.
    var istBreit: Bool { self == .breit || self == .gross }
    /// Ausführlich (ganzer Tag, längere Texte).
    var istHoch: Bool { self == .hoch || self == .gross }
    /// Wie viele Zeilen eine Liste zeigt, bevor „+ N weitere“ erscheint.
    var listenZeilen: Int {
        switch self {
        case .klein: return 3
        case .breit: return 4
        case .hoch, .gross: return 50
        }
    }
}

/// Darstellung der Kachel, in der eine Ansicht steht.
private struct KachelGroesseKey: EnvironmentKey { static let defaultValue = KachelGroesse.hoch }
extension EnvironmentValues {
    var kachelGroesse: KachelGroesse {
        get { self[KachelGroesseKey.self] }
        set { self[KachelGroesseKey.self] = newValue }
    }
}

/// „+ 3 weitere“ unter gekürzten Listen.
struct WeitereHinweis: View {
    let anzahl: Int
    var aktion: (() -> Void)? = nil
    var body: some View {
        if anzahl > 0 {
            let t = Text("+ \(anzahl) weitere").font(.caption.bold()).foregroundStyle(.secondary)
            if let aktion { Button(action: aktion) { t }.buttonStyle(.plain) } else { t }
        }
    }
}

/// Spalten wie bei den Widgets: Spaltenzahl nach Breite, jede Kachel so hoch wie ihr Inhalt.
/// Kacheln kommen der Reihe nach in die jeweils kürzeste Spalte (ohne Lücken).
/// Wie viele Spalten eine Kachel im Raster belegt (1 oder 2).
struct KachelSpalten: LayoutValueKey { static let defaultValue = 1 }

/// Raster im Stil der Apple-Widgets: feste Spalten, Kacheln über 1 oder 2 Spalten,
/// alle Kacheln einer Zeile gleich hoch (die Höhe richtet sich nach dem längsten Inhalt der Zeile).
/// Passt eine breite Kachel nicht mehr in die Zeile, rückt eine spätere schmale Kachel nach.
struct KachelRaster: Layout {
    var minBreite: CGFloat = 240
    var abstand: CGFloat = 16

    private func anordnen(_ subviews: Subviews, breite: CGFloat) -> (rahmen: [CGRect], hoehe: CGFloat) {
        let n = max(1, Int((breite + abstand) / (minBreite + abstand)))
        let spalte = (breite - CGFloat(n - 1) * abstand) / CGFloat(n)
        func weite(_ k: Int) -> CGFloat { CGFloat(k) * spalte + CGFloat(k - 1) * abstand }
        let spannen = subviews.map { min(max($0[KachelSpalten.self], 1), n) }

        // Zeilen bilden: der Reihe nach füllen, Lücken mit späteren Kacheln auffüllen.
        var offen = Array(subviews.indices)
        var zeilen: [[Int]] = []
        while !offen.isEmpty {
            var zeile: [Int] = []
            var frei = n
            var i = 0
            while i < offen.count && frei > 0 {
                if spannen[offen[i]] <= frei {
                    frei -= spannen[offen[i]]
                    zeile.append(offen.remove(at: i))
                } else if zeile.isEmpty {
                    zeile.append(offen.remove(at: i)); frei = 0
                } else {
                    i += 1
                }
            }
            zeilen.append(zeile)
        }

        var rahmen = Array(repeating: CGRect.zero, count: subviews.count)
        var y: CGFloat = 0
        for zeile in zeilen {
            let h = zeile.map { subviews[$0].sizeThatFits(ProposedViewSize(width: weite(spannen[$0]), height: nil)).height }.max() ?? 0
            var x: CGFloat = 0
            for idx in zeile {
                let w = weite(spannen[idx])
                rahmen[idx] = CGRect(x: x, y: y, width: w, height: h)
                x += w + abstand
            }
            y += h + abstand
        }
        return (rahmen, max(y - abstand, 0))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // Ohne (oder mit unendlicher) Breitenvorgabe nicht breiter als eine normale Spalte werden.
        let breite = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? min(minBreite, 320)
        return CGSize(width: breite, height: anordnen(subviews, breite: breite).hoehe)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v, r) in zip(subviews, anordnen(subviews, breite: bounds.width).rahmen) {
            v.place(at: CGPoint(x: bounds.minX + r.minX, y: bounds.minY + r.minY),
                    proposal: ProposedViewSize(width: r.width, height: r.height))
        }
    }
}

/// Bearbeitungsmodus einer Kachel: gestrichelter Rahmen, ⊖ zum Ausblenden,
/// Ziehen auf eine andere Kachel verschiebt sie dorthin. Inhalt ist dabei nicht antippbar.
struct KachelBearbeiten: ViewModifier {
    let aktiv: Bool
    let id: String
    let ausblenden: () -> Void
    let ablegen: (String) -> Void
    @State private var ziel = false

    func body(content: Content) -> some View {
        if aktiv {
            content
                .overlay {
                    // Deckt den Inhalt ab, damit im Bearbeitungsmodus nichts versehentlich angetippt wird.
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color.accentColor.opacity(ziel ? 0.12 : 0.001))
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Color.accentColor.opacity(ziel ? 1 : 0.5), style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                    }
                    .contentShape(Rectangle())
                }
                .overlay(alignment: .topLeading) {
                    Button(action: ausblenden) {
                        Image(systemName: "minus.circle.fill")
                            .font(.title)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Palette.terrakotta)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .offset(x: -14, y: -14)
                    .accessibilityLabel("Kachel ausblenden")
                }
                .scaleEffect(ziel ? 0.97 : 1)
                .draggable(id)
                .dropDestination(for: String.self) { ids, _ in
                    guard let g = ids.first else { return false }
                    ablegen(g)
                    return true
                } isTargeted: { ziel = $0 }
        } else {
            content
        }
    }
}

/// Fortschrittsring wie in Apples Aktivitäts-Widget.
struct FortschrittsRing: View {
    let wert: Double
    let farbe: Color
    var groesse: CGFloat = 44

    var body: some View {
        ZStack {
            Circle().stroke(farbe.opacity(0.18), lineWidth: 6)
            Circle()
                .trim(from: 0, to: max(0.001, min(wert, 1)))
                .stroke(farbe, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: groesse, height: groesse)
        .accessibilityLabel("\(Int((wert * 100).rounded())) Prozent")
    }
}
