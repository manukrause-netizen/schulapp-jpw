import SwiftUI

// Teile im Ort „Klassen“ (Version 2): Überblick, Sitzplan, Mitarbeit und das Gesprächsblatt für Eltern.

/// Gemeinsame Klasse des Orts; außerhalb (iPhone, schmales Fenster) mit eigener Klassenwahl.
private struct MitKlasse<Inhalt: View>: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.imOrt) private var imOrt
    @AppStorage(OrtKlasse.schluessel) private var klasseID = ""
    @ViewBuilder let inhalt: (Klasse) -> Inhalt

    var body: some View {
        if let k = store.klassen.first(where: { $0.id.uuidString == klasseID }) ?? store.klassen.first {
            Group {
                if k.schuelerSortiert.isEmpty {
                    ContentUnavailableView("Noch keine Schüler", systemImage: "person.crop.circle.badge.plus",
                                           description: Text("Trage die Schülerinnen und Schüler unter Einstellungen → Klassen → \(k.name) ein."))
                } else {
                    inhalt(k)
                }
            }
            .toolbar {
                if !imOrt && store.klassen.count > 1 {
                    ToolbarItem {
                        Picker("Klasse", selection: Binding(get: { k.id }, set: { OrtKlasse.setzen($0) })) {
                            ForEach(store.klassen) { Text($0.name).tag($0.id) }
                        }
                        .dropDown(k.name)
                    }
                }
            }
        } else {
            KeineKlassenHinweis()
        }
    }
}

// MARK: - Überblick

struct UeberblickView: View {
    var body: some View {
        MitKlasse { Ueberblick(klasse: $0) }.navigationTitle("Überblick")
    }
}

private struct Ueberblick: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @Environment(\.modulOeffnen) private var modulOeffnen
    @AppStorage("v2.notenKlasse") private var notenKlasse = ""
    @AppStorage("v2.notenFach") private var notenFach = ""
    let klasse: Klasse
    @State private var auswahl: Schueler?

    private struct Hinweis: Identifiable {
        let id = UUID()
        let kind: Schueler
        let text: String
    }

    var body: some View {
        let tabellen = store.notenFaecher(klasse: klasse.id).map { NotenTabelle(store: store, klasse: klasse, fach: $0) }
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 18, alignment: .top)], alignment: .leading, spacing: 18) {
                imBlick(tabellen)
                schnitte(tabellen)
                hausaufgaben
                termine
            }
            .padding(20)
        }
        .background(Palette.grund.ignoresSafeArea())
        .sheet(item: $auswahl) { SchuelerUebersicht(klasse: klasse.id, schuelerID: $0.id) }
        .task { await abo.laden(store.doc.einstellungen.aktiveAbos) }
    }

    private func hinweise(_ tabellen: [NotenTabelle]) -> [Hinweis] {
        let ab = Tag.plus(Date(), -28)
        let vergessen = Dictionary(grouping: store.doc.schuelerEintraege.aktiv.filter {
            $0.klasse == klasse.id && $0.art == .hausaufgabe && $0.nachgereicht == nil && $0.datum >= ab
        }, by: \.schueler)
        return klasse.schuelerSortiert.flatMap { s -> [Hinweis] in
            var h: [Hinweis] = []
            let n = vergessen[s.id]?.count ?? 0
            if n > 1 { h.append(Hinweis(kind: s, text: "\(n) vergessene Hausaufgaben in vier Wochen")) }
            for t in tabellen where s.belegt(t.fach) {
                if let x = t.schnitt(s), x >= 4.5 { h.append(Hinweis(kind: s, text: "\(t.fach): Schnitt \(NotenTabelle.zahl(x))")) }
            }
            return h
        }
    }

    private func imBlick(_ tabellen: [NotenTabelle]) -> some View {
        let liste = hinweise(tabellen)
        return Karte(titel: "Im Blick behalten", symbol: "eye") {
            if liste.isEmpty { Text("Zurzeit niemand auffällig.").foregroundStyle(.secondary) }
            ForEach(liste.prefix(12)) { h in
                Button { auswahl = h.kind } label: { zeile("\(h.kind.vorname) \(h.kind.nachname)", h.text) }.buttonStyle(.plain)
            }
            if liste.count > 12 { Text("und \(liste.count - 12) weitere").font(.footnote).foregroundStyle(.secondary) }
        }
    }

    private func schnitte(_ tabellen: [NotenTabelle]) -> some View {
        let mit = tabellen.compactMap { t -> (NotenTabelle, Double)? in
            let w = t.schueler.compactMap { t.schnitt($0) }
            return w.isEmpty ? nil : (t, w.reduce(0, +) / Double(w.count))
        }
        return Karte(titel: "Schnitt je Fach", symbol: "list.number") {
            if mit.isEmpty { Text("Noch keine Noten.").foregroundStyle(.secondary) }
            ForEach(mit, id: \.0.fach) { t, x in
                Button {
                    notenKlasse = klasse.id.uuidString
                    notenFach = t.fach
                    modulOeffnen(.noten)
                } label: {
                    zeile(t.fach, t.nachweise.count == 1 ? "1 Leistungsnachweis" : "\(t.nachweise.count) Leistungsnachweise", rechts: NotenTabelle.zahl(x))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var hausaufgaben: some View {
        let heute = Tag.start(Date())
        let liste = store.doc.hausaufgaben.aktiv.filter { $0.klasse == klasse.id && $0.faellig >= heute }
            .sorted { ($0.faellig, $0.fach) < ($1.faellig, $1.fach) }
        return Karte(titel: "Hausaufgaben", symbol: "pencil.and.list.clipboard", oeffnen: { modulOeffnen(.hausaufgaben) }) {
            if liste.isEmpty { Text("Nichts aufgegeben.").foregroundStyle(.secondary) }
            ForEach(liste.prefix(8)) { h in zeile(h.text, "\(h.fach), fällig \(Tag.relativ(h.faellig))") }
        }
    }

    private var termine: some View {
        let heute = Tag.start(Date())
        // Der Schulmanager liefert Klassenarbeiten je Jahrgangsstufe, nicht je Klasse.
        let jahrgang = Int(klasse.name.drop { !$0.isNumber }.prefix { $0.isNumber })
        let liste = store.probenZeilen(abo: abo, jahrgang: jahrgang).filter { $0.datum >= heute }.prefix(6)
        return Karte(titel: "Nächste Proben", symbol: "doc.text.magnifyingglass", oeffnen: { modulOeffnen(.proben) }) {
            if liste.isEmpty { Text("Nichts angekündigt.").foregroundStyle(.secondary) }
            ForEach(Array(liste)) { p in zeile(p.titel, p.detail, rechts: Tag.relativ(p.datum)) }
        }
    }

    private func zeile(_ titel: String, _ text: String, rechts: String? = nil) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(titel).fontWeight(.medium).lineLimit(2)
                if !text.isEmpty { Text(text).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
            }
            Spacer(minLength: 0)
            if let rechts { Text(rechts).fontWeight(.semibold).monospacedDigit() }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

// MARK: - Mitarbeit

struct MitarbeitView: View {
    var body: some View {
        MitKlasse { Mitarbeit(klasse: $0) }.navigationTitle("Mitarbeit")
    }
}

/// Plus oder Minus je Kind, Fach und Tag. Steht sofort in der Schülerakte.
private struct Mitarbeit: View {
    @EnvironmentObject private var store: SyncStore
    let klasse: Klasse
    @State private var fachWahl = ""

    private var faecher: [String] { store.eigeneFaecher(klasse) }
    private var fach: String {
        if faecher.contains(fachWahl) { return fachWahl }
        if let s = store.laufendeStunde(), s.alleKlassen.contains(klasse.id), let f = s.alleFaecher.first(where: faecher.contains) { return f }
        return faecher.first ?? ""
    }

    private func eintraege(_ s: Schueler) -> [SchuelerEintrag] {
        store.doc.schuelerEintraege.aktiv.filter { $0.schueler == s.id && $0.art == .mitarbeit && $0.fach == fach && $0.datum >= Schuljahr.beginn }
    }

    private func setzen(_ s: Schueler, plus: Bool) {
        let text = plus ? "Plus" : "Minus"
        if var e = eintraege(s).first(where: { Tag.gleich($0.datum, Date()) }) {
            if e.text == text { e.geloescht = true } else { e.text = text }
            var neu = e
            neu.geaendert = Date()
            store.aendern("Mitarbeit \(s.vorname)", papierkorb: false) { d in
                if let i = d.schuelerEintraege.firstIndex(where: { $0.id == neu.id }) { d.schuelerEintraege[i] = neu }
            }
        } else {
            let neu = SchuelerEintrag(klasse: klasse.id, schueler: s.id, art: .mitarbeit, datum: Tag.start(Date()), fach: fach, text: text)
            store.aendern("Mitarbeit \(s.vorname)", papierkorb: false) { $0.schuelerEintraege.append(neu) }
        }
    }

    var body: some View {
        let kinder = klasse.schuelerSortiert.filter { $0.belegt(fach) }
        let heute = kinder.filter { s in eintraege(s).contains { Tag.gleich($0.datum, Date()) } }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Picker("Fach", selection: Binding(get: { fach }, set: { fachWahl = $0 })) {
                        ForEach(faecher, id: \.self) { Text($0).tag($0) }
                    }
                    .dropDown(fach, titel: "Fach")
                    Text(heute == 0 ? "Tippe Plus oder Minus an, nochmal nimmt es zurück."
                         : "Heute \(heute) \(heute == 1 ? "Kind" : "Kinder") notiert, steht in der Schülerakte.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 230, maximum: 340), spacing: 12)], spacing: 12) {
                    ForEach(kinder) { kachel($0) }
                }
            }
            .padding(20)
        }
        .onChange(of: klasse.id) { fachWahl = "" }
    }

    private func kachel(_ s: Schueler) -> some View {
        let alle = eintraege(s)
        let heute = alle.first { Tag.gleich($0.datum, Date()) }?.text
        let plus = alle.filter { $0.text == "Plus" }.count
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(s.vorname).font(.headline).lineLimit(1)
                Text(s.nachname).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                if !alle.isEmpty { Text("bisher \(plus) +, \(alle.count - plus) −").font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
            knopf(s, "minus", "Minus", an: heute == "Minus", farbe: Palette.terrakotta) { setzen(s, plus: false) }
            knopf(s, "plus", "Plus", an: heute == "Plus", farbe: Palette.salbei) { setzen(s, plus: true) }
        }
        .padding(12)
        .frame(minHeight: 76)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.kachel))
    }

    private func knopf(_ s: Schueler, _ symbol: String, _ name: String, an: Bool, farbe: Color, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            Image(systemName: symbol).font(.title3.weight(.bold))
                .frame(width: 48, height: 48)
                .foregroundStyle(an ? Color.white : farbe)
                .background(Circle().fill(an ? farbe : farbe.opacity(0.14)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(s.vorname) \(s.nachname): \(name)")
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}

extension SyncStore {
    /// Fächer, die ich in der Klasse unterrichte (Stundenplan), sonst die Fächer der Klasse.
    func eigeneFaecher(_ k: Klasse) -> [String] {
        let plan = Set(doc.planStunden.aktiv.filter { $0.alleKlassen.contains(k.id) }.flatMap(\.alleFaecher))
            .subtracting(Faecher.ohneNoten).subtracting([""])
        if !plan.isEmpty { return Faecher.sortiert(Array(plan)) }
        let f = k.faecher.filter { !Faecher.ohneNoten.contains($0) }
        return Faecher.sortiert(f.isEmpty ? Faecher.mitNoten : f)
    }
}

// MARK: - Sitzplan

/// Rechnen mit Tischen: Raster 16 × 12, ein Tisch ist 2 × 2.
enum Sitzordnung {
    static let breite = 16.0, tiefe = 12.0, tisch = 2.0

    enum Vorlage: String, CaseIterable, Identifiable {
        case reihen = "Reihen", uForm = "U-Form", gruppen = "Gruppentische", einzeln = "Einzeltische"
        var id: String { rawValue }
    }

    static func ueberlappt(_ a: CGPoint, _ b: CGPoint) -> Bool { abs(a.x - b.x) < tisch - 0.01 && abs(a.y - b.y) < tisch - 0.01 }

    /// Freier Platz, der einem Wunschpunkt am nächsten liegt.
    static func freierPlatz(bei p: CGPoint, belegt: [CGPoint]) -> CGPoint {
        var beste = CGPoint(x: 0, y: 0), abstand = Double.infinity
        for i in 0...Int((breite - tisch) * 2) {
            for j in 0...Int((tiefe - tisch) * 2) {
                let q = CGPoint(x: Double(i) / 2, y: Double(j) / 2)
                let d = pow(q.x - p.x, 2) + pow(q.y - p.y, 2)
                if d < abstand, !belegt.contains(where: { ueberlappt($0, q) }) { beste = q; abstand = d }
            }
        }
        return beste
    }

    static func plaetze(_ v: Vorlage, anzahl n: Int) -> [CGPoint] {
        var p: [CGPoint] = []
        func raster(_ xs: [Double], _ ys: [Double]) { for y in ys { for x in xs { p.append(CGPoint(x: x, y: y)) } } }
        switch v {
        case .reihen:
            // Zweiertische mit Gang; bei großen Klassen ohne Gang.
            let xs: [Double] = n <= 30 ? [0, 2, 6, 8, 12, 14] : [0, 2, 4, 6, 8, 10, 12, 14]
            let reihen = max(1, Int((Double(n) / Double(xs.count)).rounded(.up)))
            let schritt = reihen > 1 ? min(3, ((tiefe - tisch) / Double(reihen - 1) * 2).rounded(.down) / 2) : 0
            raster(xs, (0..<min(reihen, 6)).map { Double($0) * schritt })
        case .uForm:
            for y in stride(from: 0.0, through: 10, by: 2) { p.append(CGPoint(x: 0, y: y)) }
            for x in stride(from: 2.0, through: 12, by: 2) { p.append(CGPoint(x: x, y: 10)) }
            for y in stride(from: 10.0, through: 0, by: -2) { p.append(CGPoint(x: 14, y: y)) }
            // Zweites U innen
            for y in stride(from: 0.0, through: 6, by: 2) { p.append(CGPoint(x: 3.5, y: y)) }
            for x in [5.5, 7.5] { p.append(CGPoint(x: x, y: 6)) }
            for y in stride(from: 6.0, through: 0, by: -2) { p.append(CGPoint(x: 10.5, y: y)) }
        case .gruppen:
            let ys: [Double] = n <= 24 ? [1, 7] : [0, 4, 8]
            for y in ys { for x in [0.0, 6, 12] { raster([x, x + 2], [y, y + 2]) } }
        case .einzeln:
            raster(n <= 25 ? [0, 3.5, 7, 10.5, 14] : [0, 2.5, 5.5, 8.5, 11.5, 14], [0, 2.5, 5, 7.5, 10])
        }
        p = Array(p.prefix(n))
        while p.count < n { p.append(freierPlatz(bei: CGPoint(x: 7, y: 10), belegt: p)) }
        return p
    }
}

extension SyncStore {
    /// Tische aller Kinder der Klasse. Wer neu ist, bekommt den nächsten freien Platz.
    func tische(_ k: Klasse) -> [Sitzplan.Tisch] {
        let kinder = k.schuelerSortiert
        guard let plan = doc.sitzplaene.aktiv.filter({ $0.klasse == k.id }).max(by: { $0.geaendert < $1.geaendert }) else {
            return zip(kinder, Sitzordnung.plaetze(.reihen, anzahl: kinder.count)).map { Sitzplan.Tisch(schueler: $0.id, x: $1.x, y: $1.y) }
        }
        let ids = Set(kinder.map(\.id))
        var t = plan.tische.filter { ids.contains($0.schueler) }
        for s in kinder where !t.contains(where: { $0.schueler == s.id }) {
            let p = Sitzordnung.freierPlatz(bei: CGPoint(x: 7, y: 10), belegt: t.map { CGPoint(x: $0.x, y: $0.y) })
            t.append(Sitzplan.Tisch(schueler: s.id, x: p.x, y: p.y))
        }
        return t
    }

    func setzeTische(_ t: [Sitzplan.Tisch], _ k: Klasse, name: String) {
        aendern(name, papierkorb: false) { d in
            let stellen = d.sitzplaene.indices.filter { !d.sitzplaene[$0].geloescht && d.sitzplaene[$0].klasse == k.id }
            if let i = stellen.max(by: { d.sitzplaene[$0].geaendert < d.sitzplaene[$1].geaendert }) {
                d.sitzplaene[i].tische = t
                d.sitzplaene[i].geaendert = Date()
            } else {
                d.sitzplaene.append(Sitzplan(klasse: k.id, tische: t))
            }
        }
    }
}

struct SitzplanView: View {
    var body: some View {
        MitKlasse { SitzplanBereich(klasse: $0) }.navigationTitle("Sitzplan")
    }
}

private struct SitzplanBereich: View {
    @EnvironmentObject private var store: SyncStore
    let klasse: Klasse
    @AppStorage("v2.sitzplanGedreht") private var gedreht = false
    /// Kürzel (z. B. LRS) sind aus, damit sie niemand im Vorbeigehen liest.
    @State private var kuerzel = false
    @State private var aendern = false
    @State private var zeigen = false
    @State private var akte: Schueler?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlussLayout(abstand: 8) {
                Button(aendern ? "Fertig" : "Anordnung ändern", systemImage: aendern ? "checkmark" : "arrow.up.and.down.and.arrow.left.and.right") {
                    withAnimation { aendern.toggle() }
                }
                .buttonStyle(.borderedProminent)
                if aendern {
                    ForEach(Sitzordnung.Vorlage.allCases) { v in Button(v.rawValue) { stelle(v) } }
                } else {
                    Button("Der Klasse zeigen", systemImage: "play.rectangle") { zeigen = true }
                    Button(kuerzel ? "Kürzel aus" : "Kürzel an", systemImage: "tag") { kuerzel.toggle() }
                }
                Button("Drehen", systemImage: "arrow.triangle.2.circlepath") { withAnimation { gedreht.toggle() } }
            }
            .buttonStyle(.bordered)
            Text(aendern ? "Tisch an eine freie Stelle ziehen. Auf einen anderen Tisch gezogen, tauschen beide. Eine Vorlage stellt alle Tische neu."
                 : "Kind antippen öffnet die Schülerakte.")
                .font(.subheadline).foregroundStyle(.secondary)
            Klassenzimmer(klasse: klasse, gedreht: gedreht, kuerzel: kuerzel, aendern: aendern) { akte = $0 }
        }
        .padding(20)
        .onChange(of: klasse.id) { aendern = false }
        .sheet(item: $akte) { SchuelerUebersicht(klasse: klasse.id, schuelerID: $0.id) }
        #if os(iOS)
        .fullScreenCover(isPresented: $zeigen) { vollbild }
        #else
        .sheet(isPresented: $zeigen) { vollbild.frame(minWidth: 1100, minHeight: 760) }
        #endif
    }

    /// Für den Beamer: nur Vornamen und der erste Buchstabe des Nachnamens, keine Akte, keine Kürzel.
    private var vollbild: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Sitzplan \(klasse.name)").font(.largeTitle.bold())
                Spacer()
                Button("Beenden") { zeigen = false }.buttonStyle(.bordered).keyboardShortcut(.cancelAction)
            }
            Klassenzimmer(klasse: klasse, gedreht: gedreht, kuerzel: false, aendern: false, antippen: nil)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.grund.ignoresSafeArea())
    }

    private func stelle(_ v: Sitzordnung.Vorlage) {
        // Wer vorne links sitzt, bleibt vorne links: Reihenfolge nach dem jetzigen Platz.
        let alt = store.tische(klasse).sorted { ($0.y, $0.x) < ($1.y, $1.x) }
        let neu = zip(alt, Sitzordnung.plaetze(v, anzahl: alt.count)).map { Sitzplan.Tisch(schueler: $0.schueler, x: $1.x, y: $1.y) }
        withAnimation { store.setzeTische(neu, klasse, name: "Sitzplan: \(v.rawValue)") }
    }
}

private struct Klassenzimmer: View {
    @EnvironmentObject private var store: SyncStore
    let klasse: Klasse
    let gedreht: Bool
    let kuerzel: Bool
    let aendern: Bool
    var antippen: ((Schueler) -> Void)?
    @State private var gezogen: UUID?
    @State private var versatz: CGSize = .zero

    var body: some View {
        VStack(spacing: 10) {
            if !gedreht { pult }
            GeometryReader { geo in
                let ex = geo.size.width / Sitzordnung.breite, ey = geo.size.height / Sitzordnung.tiefe
                let tische = store.tische(klasse)
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.kachel)
                    ForEach(tische) { t in
                        if let s = klasse.schueler?.first(where: { $0.id == t.schueler }) {
                            let p = anzeige(CGPoint(x: t.x, y: t.y))
                            tisch(s)
                                .frame(width: ex * 2 - 6, height: ey * 2 - 6)
                                .contentShape(Rectangle())
                                .onTapGesture { if !aendern { antippen?(s) } }
                                .offset(gezogen == s.id ? versatz : .zero)
                                .offset(x: p.x * ex + 3, y: p.y * ey + 3)
                                .zIndex(gezogen == s.id ? 1 : 0)
                                .gesture(ziehen(t, tische, ex, ey), including: aendern ? .all : .subviews)
                        }
                    }
                }
            }
            .aspectRatio(16 / 10, contentMode: .fit)
            if gedreht { pult }
        }
        .frame(maxWidth: .infinity)
    }

    private var pult: some View {
        Text("Tafel und Pult").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            .frame(maxWidth: 320, minHeight: 34)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.08)))
    }

    private func tisch(_ s: Schueler) -> some View {
        VStack(spacing: 1) {
            Text(s.vorname).font(.headline).lineLimit(1).minimumScaleFactor(0.5)
            Text("\(s.nachname.prefix(1)).").font(.subheadline).foregroundStyle(.secondary)
            if kuerzel && !s.kuerzel.isEmpty {
                Text(s.kuerzel.joined(separator: " ")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.kupfer).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.accentColor.opacity(gezogen == s.id ? 0.35 : 0.13)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(aendern ? Color.accentColor.opacity(0.6) : Color.primary.opacity(0.08), style: StrokeStyle(lineWidth: aendern ? 1.5 : 1, dash: aendern ? [5, 4] : [])))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// Gespeicherter Platz ↔ Platz auf dem Bildschirm (gedreht = Blick vom Pult).
    private func anzeige(_ p: CGPoint) -> CGPoint {
        gedreht ? CGPoint(x: Sitzordnung.breite - Sitzordnung.tisch - p.x, y: Sitzordnung.tiefe - Sitzordnung.tisch - p.y) : p
    }

    private func ziehen(_ t: Sitzplan.Tisch, _ alle: [Sitzplan.Tisch], _ ex: CGFloat, _ ey: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { g in gezogen = t.schueler; versatz = g.translation }
            .onEnded { g in
                let von = anzeige(CGPoint(x: t.x, y: t.y))
                let x = min(max(von.x + g.translation.width / ex, 0), Sitzordnung.breite - Sitzordnung.tisch)
                let y = min(max(von.y + g.translation.height / ey, 0), Sitzordnung.tiefe - Sitzordnung.tisch)
                let ziel = anzeige(CGPoint(x: (x * 2).rounded() / 2, y: (y * 2).rounded() / 2))
                withAnimation(.snappy) {
                    ablegen(t, bei: ziel, alle)
                    gezogen = nil
                    versatz = .zero
                }
            }
    }

    private func ablegen(_ t: Sitzplan.Tisch, bei p: CGPoint, _ alle: [Sitzplan.Tisch]) {
        guard let i = alle.firstIndex(where: { $0.schueler == t.schueler }) else { return }
        var neu = alle
        let andere = alle.indices.filter { $0 != i }
        let name = klasse.schueler?.first { $0.id == t.schueler }?.vorname ?? ""
        // Mehr als zur Hälfte auf einem anderen Tisch: tauschen.
        if let j = andere.first(where: { abs(alle[$0].x - p.x) <= 1 && abs(alle[$0].y - p.y) <= 1 }) {
            (neu[i].x, neu[i].y) = (alle[j].x, alle[j].y)
            (neu[j].x, neu[j].y) = (alle[i].x, alle[i].y)
            store.setzeTische(neu, klasse, name: "Plätze getauscht")
        } else {
            let belegt = andere.map { CGPoint(x: alle[$0].x, y: alle[$0].y) }
            let q = belegt.contains { Sitzordnung.ueberlappt($0, p) } ? Sitzordnung.freierPlatz(bei: p, belegt: belegt) : p
            guard q.x != t.x || q.y != t.y else { return }
            (neu[i].x, neu[i].y) = (q.x, q.y)
            store.setzeTische(neu, klasse, name: "\(name) umgesetzt")
        }
    }
}

// MARK: - Gesprächsblatt

/// Elterngespräch vorbereiten: aus Noten und Akte zusammengestellt, alles änderbar.
struct GespraechsBlatt: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let klasse: Klasse
    let schueler: Schueler
    @State private var gut = ""
    @State private var sprechen = ""
    @State private var vereinbart = ""
    @State private var vorschau: URL?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    feld("Was läuft gut?", $gut)
                } header: { Text("Das läuft gut") } footer: { Text("Aus Noten und Schülerakte zusammengestellt. Du kannst alles ändern.") }
                Section("Darüber sprechen") { feld("Was ist wichtig?", $sprechen) }
                Section("Vereinbart") { feld("Was machen Kind, Eltern und Schule bis wann?", $vereinbart) }
                Section {
                    Button("Als PDF", systemImage: "doc.richtext") { vorschau = pdf() }
                } footer: { Text("Das PDF enthält Schülerdaten. Gib es nur den Eltern und lösche es danach.") }
            }
            .formStyle(.grouped)
            .navigationTitle("Gespräch über \(schueler.vorname)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("In der Akte speichern") {
                        store.speichere(SchuelerEintrag(klasse: klasse.id, schueler: schueler.id, art: .elterngespraech, datum: Tag.start(Date()), text: text),
                                        in: \.schuelerEintraege)
                        dismiss()
                    }
                    .disabled(text.isEmpty)
                }
            }
            .onAppear(perform: vorbereiten)
            .pdfVorschau($vorschau)
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 580, minHeight: 560, idealHeight: 660)
        #endif
    }

    private func feld(_ hinweis: String, _ t: Binding<String>) -> some View {
        TextField(hinweis, text: t, axis: .vertical).lineLimit(3...10).labelsHidden()
    }

    private var text: String {
        [("Das läuft gut", gut), ("Darüber gesprochen", sprechen), ("Vereinbart", vereinbart)]
            .map { ($0.0, $0.1.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.1.isEmpty }.map { "\($0.0): \($0.1)" }.joined(separator: "\n")
    }

    private func vorbereiten() {
        guard gut.isEmpty && sprechen.isEmpty else { return }
        let schnitte = store.notenFaecher(klasse: klasse.id).filter { schueler.belegt($0) }
            .compactMap { f in NotenTabelle(store: store, klasse: klasse, fach: f).schnitt(schueler).map { (f, $0) } }
            .sorted { $0.1 < $1.1 }
        let ab = Tag.plus(Date(), -28)
        let akte = store.doc.schuelerEintraege.aktiv.filter { $0.schueler == schueler.id }
        let vergessen = akte.filter { $0.art == .hausaufgabe && $0.nachgereicht == nil && $0.datum >= ab }.count
        let mitarbeit = akte.filter { $0.art == .mitarbeit && $0.datum >= ab }
        let plus = mitarbeit.filter { $0.text == "Plus" }.count
        // Beobachtungen unbewertet unter „Darüber sprechen“: Ob sie gut oder schlecht sind, entscheidet die Lehrkraft.
        let beobachtet = akte.filter { [.arbeitsverhalten, .sozialverhalten].contains($0.art) && $0.datum >= Tag.plus(Date(), -90) }
            .sorted { $0.datum > $1.datum }.prefix(5).map(\.text)

        var g: [String] = [], s: [String] = []
        g += schnitte.filter { $0.1 <= 3 }.prefix(3).map { "\($0.0): Schnitt \(NotenTabelle.zahl($0.1))" }
        if plus > 0 { g.append("Mitarbeit: \(plus) Plus in vier Wochen") }
        s += schnitte.filter { $0.1 >= 4 }.reversed().map { "\($0.0): Schnitt \(NotenTabelle.zahl($0.1))" }
        if vergessen > 0 { s.append(vergessen == 1 ? "1 vergessene Hausaufgabe in vier Wochen" : "\(vergessen) vergessene Hausaufgaben in vier Wochen") }
        if mitarbeit.count > plus { s.append("Mitarbeit: \(mitarbeit.count - plus) Minus in vier Wochen") }
        s += beobachtet
        gut = g.joined(separator: "\n")
        sprechen = s.joined(separator: "\n")
    }

    private func pdf() -> URL? {
        PDFSchreiber.schreibe("Elterngespräch \(schueler.vorname) \(schueler.nachname)", quer: false,
                              seiten: [AnyView(GespraechsSeite(klasse: klasse.name, name: "\(schueler.vorname) \(schueler.nachname)",
                                                               gut: gut, sprechen: sprechen, vereinbart: vereinbart))])
    }
}

private struct GespraechsSeite: View {
    let klasse: String
    let name: String
    let gut: String
    let sprechen: String
    let vereinbart: String

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Elterngespräch").font(.system(size: 22, weight: .bold))
                Text("\(name), Klasse \(klasse), \(Date().formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "de_DE"))))").font(.system(size: 12))
            }
            abschnitt("Das läuft gut", gut)
            abschnitt("Darüber sprechen", sprechen)
            abschnitt("Vereinbart", vereinbart)
            Spacer(minLength: 0)
            HStack(spacing: 40) { unterschrift("Eltern"); unterschrift("Schülerin / Schüler"); unterschrift("Lehrkraft") }
        }
        .padding(48)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(.black)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }

    private func abschnitt(_ titel: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titel).font(.system(size: 13, weight: .bold))
            Text(text.isEmpty ? " " : text).font(.system(size: 11)).lineSpacing(3)
                .frame(maxWidth: .infinity, minHeight: 90, alignment: .topLeading)
                .padding(10)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.black.opacity(0.3), lineWidth: 0.7))
        }
    }

    private func unterschrift(_ wer: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Rectangle().fill(Color.black).frame(height: 0.7)
            Text(wer).font(.system(size: 9))
        }
        .frame(maxWidth: .infinity)
    }
}
