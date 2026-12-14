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
        LazyVGrid(columns: [GridItem(.adaptive(minimum: groesse == .gross ? 120 : 100), spacing: 6)], spacing: 6) {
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
                    .font(.callout).foregroundStyle(.green).lineLimit(1)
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
                            .background(Capsule().fill((vorgezeigt == gesamt ? Color.green : Color.accentColor).opacity(0.15)))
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
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(l.titel).lineLimit(1)
                            Text(store.klassenName(l.klasse)).font(.caption).foregroundStyle(.secondary)
                            if groesse != .klein && st.gesamt > 0 {
                                ProgressView(value: Double(st.fertig), total: Double(st.gesamt))
                            }
                        }
                        Spacer()
                        Text("\(st.fertig)/\(st.gesamt)")
                            .font(.caption.bold().monospacedDigit())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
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
                    Label("Alles erledigt, was gerade ansteht.", systemImage: "checkmark.circle").foregroundStyle(.green)
                }
                ForEach(faellig) { b in
                    zeile(b.titel, detail: b.zr.zeit, symbol: b.zr.symbol, farbe: .accentColor) { auswahl = .init(belehrung: b, klasse: k) }
                }
                ForEach(nach, id: \.belehrung.id) { p in
                    zeile(p.belehrung.titel, detail: "\(p.offen) Nachbelehrung\(p.offen == 1 ? "" : "en") offen",
                          symbol: "person.badge.clock", farbe: .orange) {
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

// MARK: - Kachelgröße und Raster

/// Größe einer Kachel auf „Heute“ in Rasterfeldern (Breite × Höhe).
enum KachelGroesse: String, CaseIterable, Identifiable {
    case klein, breit, hoch, gross
    var id: String { rawValue }
    var name: String {
        switch self {
        case .klein: return "Klein"
        case .breit: return "Breit"
        case .hoch: return "Hoch"
        case .gross: return "Groß"
        }
    }
    var symbol: String {
        switch self {
        case .klein: return "square"
        case .breit: return "rectangle"
        case .hoch: return "rectangle.portrait"
        case .gross: return "square.grid.2x2"
        }
    }
    var spanne: KachelSpanne.Wert {
        switch self {
        case .klein: return .init(breite: 1, hoehe: 1)
        case .breit: return .init(breite: 2, hoehe: 1)
        case .hoch: return .init(breite: 1, hoehe: 2)
        case .gross: return .init(breite: 2, hoehe: 2)
        }
    }
}

extension KachelGroesse {
    /// Zwei Spalten breit.
    var istBreit: Bool { self == .breit || self == .gross }
    /// Zwei Zeilen hoch.
    var istHoch: Bool { self == .hoch || self == .gross }
    /// Wie viele Zeilen eine Liste in der Kachel zeigt, bevor „+ N weitere“ erscheint.
    var listenZeilen: Int {
        switch self {
        case .klein: return 3
        case .breit: return 4
        case .hoch: return 9
        case .gross: return 12
        }
    }
}

/// Größe der Kachel, in der eine Ansicht steht (für Inhalte, die sich an die Größe anpassen).
private struct KachelGroesseKey: EnvironmentKey { static let defaultValue = KachelGroesse.klein }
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

struct KachelSpanne: LayoutValueKey {
    struct Wert: Equatable { var breite: Int; var hoehe: Int }
    static let defaultValue = Wert(breite: 1, hoehe: 1)
}

/// Raster wie bei den Widgets: Spaltenzahl nach Breite, Kacheln belegen 1–2 Spalten und 1–2 Zeilen
/// und werden lückenlos von oben links aufgefüllt.
struct KachelRaster: Layout {
    var minBreite: CGFloat = 320
    var zeilenHoehe: CGFloat
    var abstand: CGFloat = 16

    private struct Platz { var spalte: Int; var zeile: Int; var breite: Int; var hoehe: Int }

    private func spalten(_ breite: CGFloat) -> Int { max(1, Int((breite + abstand) / (minBreite + abstand))) }

    private func anordnen(_ subviews: Subviews, spalten n: Int) -> (plaetze: [Platz], zeilen: Int) {
        var belegt: [[Bool]] = []
        var plaetze: [Platz] = []
        func frei(_ z: Int, _ s: Int, _ b: Int, _ h: Int) -> Bool {
            for zz in z..<(z + h) where zz < belegt.count {
                for ss in s..<(s + b) where belegt[zz][ss] { return false }
            }
            return true
        }
        for v in subviews {
            let w = v[KachelSpanne.self]
            let b = min(max(w.breite, 1), n), h = max(w.hoehe, 1)
            var z = 0
            suche: while true {
                for s in 0...(n - b) where frei(z, s, b, h) {
                    while belegt.count < z + h { belegt.append(Array(repeating: false, count: n)) }
                    for zz in z..<(z + h) { for ss in s..<(s + b) { belegt[zz][ss] = true } }
                    plaetze.append(Platz(spalte: s, zeile: z, breite: b, hoehe: h))
                    break suche
                }
                z += 1
            }
        }
        return (plaetze, belegt.count)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let breite = proposal.width ?? minBreite
        let zeilen = anordnen(subviews, spalten: spalten(breite)).zeilen
        let hoehe = zeilen == 0 ? 0 : CGFloat(zeilen) * zeilenHoehe + CGFloat(zeilen - 1) * abstand
        return CGSize(width: breite, height: hoehe)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let n = spalten(bounds.width)
        let spaltenBreite = (bounds.width - CGFloat(n - 1) * abstand) / CGFloat(n)
        let plaetze = anordnen(subviews, spalten: n).plaetze
        for (v, p) in zip(subviews, plaetze) {
            let w = CGFloat(p.breite) * spaltenBreite + CGFloat(p.breite - 1) * abstand
            let h = CGFloat(p.hoehe) * zeilenHoehe + CGFloat(p.hoehe - 1) * abstand
            v.place(at: CGPoint(x: bounds.minX + CGFloat(p.spalte) * (spaltenBreite + abstand),
                                y: bounds.minY + CGFloat(p.zeile) * (zeilenHoehe + abstand)),
                    proposal: ProposedViewSize(width: w, height: h))
        }
    }
}
