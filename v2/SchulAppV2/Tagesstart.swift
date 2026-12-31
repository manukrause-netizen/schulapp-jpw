import SwiftUI

// „Dein Tag“ (Version 2): Hausaufgabenkontrolle, To-do und der Rest des Tages auf einer Seite.
// Mit „Erledigt“ wird die Kontrolle abgeschlossen. Erst dann kommt „Hausaufgabe vergessen“ in die Akten.

// MARK: - Stunden

extension SyncStore {
    /// Die Stunde, die gerade läuft (nicht ausgefallen).
    func laufendeStunde(_ jetzt: Date = Date()) -> Unterricht? {
        let min = Tag.minutenSeitMitternacht(jetzt)
        return unterricht(am: Tag.start(jetzt)).first {
            let z = Schuljahr.stunden[$0.stunde]
            return !$0.ausgefallen && z.beginn <= min && min < z.ende
        }
    }

    /// Stunden, die heute noch beginnen.
    func nochHeute(_ jetzt: Date = Date()) -> [Unterricht] {
        let min = Tag.minutenSeitMitternacht(jetzt)
        return unterricht(am: Tag.start(jetzt)).filter { !$0.ausgefallen && Schuljahr.stunden[$0.stunde].beginn > min }
            .sorted { $0.stunde < $1.stunde }
    }
}

// MARK: - Hausaufgabenkontrolle

extension Hausaufgabe {
    enum Stand { case leer, teilweise, fertig }

    func hatVorgezeigt(_ s: UUID) -> Bool { vorgezeigt?[s.uuidString] == true }
    func istAusgenommen(_ s: UUID) -> Bool { ausgenommen?[s.uuidString] == true }

    /// Wie weit ist die Kontrolle? Unter der Hälfte gilt sie als angefangen, nicht als fertig.
    func stand(_ kinder: [Schueler]) -> Stand {
        let n = kinder.filter { hatVorgezeigt($0.id) }.count
        if n == 0 { return .leer }
        return n * 2 < kinder.count ? .teilweise : .fertig
    }
}

extension SyncStore {
    /// Kinder, die diese Hausaufgabe haben (bei Wahlfächern nur, wer das Fach belegt).
    func haKinder(_ h: Hausaufgabe) -> [Schueler] {
        klasse(h.klasse)?.schuelerSortiert.filter { $0.belegt(h.fach) } ?? []
    }

    /// Fällige Hausaufgaben, deren Kontrolle noch nicht abgeschlossen ist: von heute, vom letzten Schultag
    /// und angefangene Kontrollen der letzten sieben Tage.
    func offeneKontrollen(klasse: UUID? = nil, am tag: Date = Date()) -> [Hausaufgabe] {
        let heute = Tag.start(tag), letzter = Schuljahr.vorherigerSchultag(vor: heute)
        return doc.hausaufgaben.aktiv.filter { h in
            guard klasse == nil || h.klasse == klasse, h.kontrolliert != true, h.ausgelassen != true else { return false }
            let f = Tag.start(h.faellig)
            guard f <= heute else { return false }
            return f == heute || f == letzter || (f >= Tag.plus(heute, -7) && (h.vorgezeigt ?? [:]).values.contains(true))
        }
        .sorted { ($0.faellig, klassenName($0.klasse), $0.fach) < ($1.faellig, klassenName($1.klasse), $1.fach) }
    }

    /// Vorgezeigt an/aus. Ist die Kontrolle schon abgeschlossen, wird die Akte gleich angepasst.
    func vorgezeigtUmschalten(_ ha: UUID, _ schueler: UUID) {
        let jetzt = doc.hausaufgaben.first { $0.id == ha }?.hatVorgezeigt(schueler) ?? false
        vorgezeigtSetzen([ha], schueler, !jetzt)
    }

    /// Großer Kreis: alle Hausaufgaben eines Schülers auf einmal (sind schon alle vorgezeigt, werden alle zurückgesetzt).
    func alleUmschalten(_ has: [UUID], _ schueler: UUID) {
        let alle = has.allSatisfy { id in doc.hausaufgaben.first { $0.id == id }?.hatVorgezeigt(schueler) == true }
        vorgezeigtSetzen(has, schueler, !alle)
    }

    func vorgezeigtSetzen(_ has: [UUID], _ schueler: UUID, _ neu: Bool) {
        aendern("Hausaufgabenkontrolle", papierkorb: false) { d in
            for ha in has {
                guard let i = d.hausaufgaben.firstIndex(where: { $0.id == ha }) else { continue }
                d.hausaufgaben[i].vorgezeigt = (d.hausaufgaben[i].vorgezeigt ?? [:]).merging([schueler.uuidString: neu]) { _, n in n }
                // Weiter kontrolliert, obwohl „ausgelassen“: Die Kontrolle ist wieder offen.
                if d.hausaufgaben[i].ausgelassen == true { d.hausaufgaben[i].ausgelassen = nil }
                d.hausaufgaben[i].geaendert = Date()
                d.akteAnpassen(d.hausaufgaben[i], schueler, zurueckgenommen: !neu)
            }
        }
    }

    /// Alle Kinder haben alle gewählten Hausaufgaben.
    func alleVorgezeigt(_ has: [Hausaufgabe]) {
        let kinder = Dictionary(uniqueKeysWithValues: has.map { ($0.id, haKinder($0).map(\.id)) })
        aendern("Alle vorgezeigt", papierkorb: false) { d in
            for i in d.hausaufgaben.indices {
                guard let ks = kinder[d.hausaufgaben[i].id] else { continue }
                var v = d.hausaufgaben[i].vorgezeigt ?? [:]
                for k in ks { v[k.uuidString] = true }
                d.hausaufgaben[i].vorgezeigt = v
                d.hausaufgaben[i].ausgelassen = nil
                d.hausaufgaben[i].geaendert = Date()
                let h = d.hausaufgaben[i]
                for k in ks { d.akteAnpassen(h, k) }
            }
        }
    }

    /// Kontrolle abschließen: Wer nicht vorgezeigt hat und nicht ausgenommen ist, bekommt „Hausaufgabe vergessen“.
    func kontrolleAbschliessen(_ has: [Hausaufgabe]) {
        let kinder = Dictionary(uniqueKeysWithValues: has.map { ($0.id, haKinder($0).map(\.id)) })
        guard !kinder.isEmpty else { return }
        aendern("Kontrolle erledigt", papierkorb: false) { d in
            for i in d.hausaufgaben.indices where kinder[d.hausaufgaben[i].id] != nil {
                d.hausaufgaben[i].kontrolliert = true
                d.hausaufgaben[i].ausgelassen = nil
                d.hausaufgaben[i].geaendert = Date()
            }
            for h in d.hausaufgaben { for k in kinder[h.id] ?? [] { d.akteAnpassen(h, k) } }
        }
    }

    /// Heute nicht kontrollieren: Es wird niemand eingetragen.
    func kontrolleAuslassen(_ ha: UUID) {
        aendern("Kontrolle ausgelassen") { d in
            guard let i = d.hausaufgaben.firstIndex(where: { $0.id == ha }) else { return }
            d.hausaufgaben[i].ausgelassen = true
            d.hausaufgaben[i].geaendert = Date()
        }
    }

    /// Kind zählt bei dieser Hausaufgabe nicht (z. B. war es krank).
    func ausnehmenUmschalten(_ ha: UUID, _ schueler: UUID) {
        aendern("Ausnahme geändert", papierkorb: false) { d in
            guard let i = d.hausaufgaben.firstIndex(where: { $0.id == ha }) else { return }
            let neu = !d.hausaufgaben[i].istAusgenommen(schueler)
            d.hausaufgaben[i].ausgenommen = (d.hausaufgaben[i].ausgenommen ?? [:]).merging([schueler.uuidString: neu]) { _, n in n }
            d.hausaufgaben[i].geaendert = Date()
            d.akteAnpassen(d.hausaufgaben[i], schueler)
        }
    }
}

extension SyncDocument {
    /// Bringt den Eintrag „Hausaufgabe vergessen“ eines Kindes auf den Stand der Kontrolle.
    /// Je Fach und Fälligkeitstag gibt es höchstens einen Eintrag, auch bei mehreren Hausaufgaben.
    mutating func akteAnpassen(_ h: Hausaufgabe, _ kind: UUID, zurueckgenommen: Bool = false) {
        let zusammen = hausaufgaben.filter {
            !$0.geloescht && $0.klasse == h.klasse && $0.fach == h.fach && Tag.gleich($0.faellig, h.faellig) && $0.ausgelassen != true
        }
        let nichtVorgezeigt = zusammen.filter { !$0.hatVorgezeigt(kind) }
        let vergessen = nichtVorgezeigt.filter { $0.kontrolliert == true && !$0.istAusgenommen(kind) }
        let stelle = schuelerEintraege.firstIndex {
            !$0.geloescht && $0.schueler == kind && $0.art == .hausaufgabe && $0.fach == h.fach && Tag.gleich($0.datum, h.faellig)
        }
        if let i = stelle {
            if vergessen.isEmpty {
                // Eintrag von Hand, Kontrolle noch offen und nicht alles vorgezeigt: stehen lassen.
                guard nichtVorgezeigt.allSatisfy({ $0.istAusgenommen(kind) }), schuelerEintraege[i].nachgereicht == nil else { return }
                if !nichtVorgezeigt.isEmpty || Tag.gleich(Date(), h.faellig) {
                    schuelerEintraege[i].geloescht = true
                } else {
                    schuelerEintraege[i].nachgereicht = Date()
                }
                schuelerEintraege[i].geaendert = Date()
            } else if zurueckgenommen, schuelerEintraege[i].nachgereicht != nil {
                schuelerEintraege[i].nachgereicht = nil
                schuelerEintraege[i].geaendert = Date()
            }
        } else if !vergessen.isEmpty {
            schuelerEintraege.append(SchuelerEintrag(klasse: h.klasse, schueler: kind, art: .hausaufgabe, datum: Tag.start(h.faellig),
                                                     fach: h.fach, text: vergessen.map(\.text).joined(separator: "; ")))
        }
    }
}

// MARK: - Kacheln zum Abhaken

/// Schülerkacheln für eine oder mehrere Hausaufgaben: Name = alle gewählten, kleiner Kreis = nur diese eine.
struct KontrollKacheln: View {
    @EnvironmentObject private var store: SyncStore
    let klasse: Klasse
    let hausaufgaben: [Hausaufgabe]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 210, maximum: 320), spacing: 12)], spacing: 12) {
            ForEach(klasse.schuelerSortiert) { s in
                let has = hausaufgaben.filter { s.belegt($0.fach) }
                if !has.isEmpty {
                    SchuelerKachel(s: s, kontrollen: has)
                        .onTapGesture { store.alleUmschalten(has.map(\.id), s.id) }
                        .accessibilityAddTraits(.isButton)
                }
            }
        }
    }
}

/// Knöpfe zum An- und Abwählen der Hausaufgaben, die gerade kontrolliert werden.
struct HausaufgabenChips: View {
    let hausaufgaben: [Hausaufgabe]
    let gewaehlt: Set<UUID>
    let umschalten: (Hausaufgabe) -> Void

    var body: some View {
        FlussLayout(abstand: 8) {
            ForEach(hausaufgaben) { h in
                let an = gewaehlt.contains(h.id)
                Button { umschalten(h) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: an ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(an ? Color.accentColor : Color.secondary)
                        if !Tag.gleich(h.faellig, Date()) { Text(Tag.relativ(h.faellig)).foregroundStyle(.secondary) }
                        Text(h.fach).fontWeight(.semibold).foregroundStyle(FachFarbe.farbe(h.fach))
                        Text(h.text).lineLimit(1)
                    }
                    .font(.subheadline)
                    .frame(maxWidth: 360, alignment: .leading).fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 12).frame(minHeight: 44)
                    .background(Capsule().fill(an ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.05)))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(an ? .isSelected : [])
            }
        }
    }
}

// MARK: - Dein Tag

struct TagView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.modulOeffnen) private var modulOeffnen
    @AppStorage("v2.haKlasse") private var klasseID = ""
    /// nil = Vorauswahl (alles, was heute fällig ist).
    @State private var gewaehlt: Set<UUID>?
    @State private var erledigtZeigen = false
    @State private var neuesTodo = ""
    @State private var geradeErledigt: Set<UUID> = []
    @State private var breite: CGFloat = 1000

    /// Zuerst die Klassen, die heute dran sind oder noch offene Kontrollen haben.
    private var klassen: [Klasse] {
        let heute = Set(store.unterricht(am: Date()).filter { !$0.ausgefallen }.flatMap(\.alleKlassen))
            .union(store.offeneKontrollen().map(\.klasse))
        let k = store.klassen.filter { heute.contains($0.id) }
        return k.isEmpty ? store.klassen : k
    }
    private var klasse: Klasse? { klassen.first { $0.id.uuidString == klasseID } ?? klassen.first }

    /// Heute fällige Hausaufgaben der Klasse und ältere, deren Kontrolle noch offen ist.
    private func auswahl(_ k: Klasse) -> [Hausaufgabe] {
        let offen = store.offeneKontrollen(klasse: k.id)
        let ids = Set(offen.map(\.id))
        let heute = store.doc.hausaufgaben.aktiv.filter { $0.klasse == k.id && Tag.gleich($0.faellig, Date()) && !ids.contains($0.id) }
        return (offen + heute).sorted { ($1.faellig, $0.fach, $0.text) < ($0.faellig, $1.fach, $1.text) }
    }

    private func aktive(_ alle: [Hausaufgabe]) -> [Hausaufgabe] {
        if let g = gewaehlt { return alle.filter { g.contains($0.id) } }
        let heute = alle.filter { Tag.gleich($0.faellig, Date()) }
        return heute.isEmpty ? alle : heute
    }

    var body: some View {
        ScrollView {
            if store.klassen.isEmpty {
                KeineKlassenHinweis()
            } else if breite > 860 {
                HStack(alignment: .top, spacing: 18) {
                    kontrolle.frame(maxWidth: .infinity)
                    VStack(spacing: 18) { todo; restDesTages }.frame(width: 300)
                }
                .padding(20)
            } else {
                VStack(spacing: 18) { kontrolle; todo; restDesTages }.padding(16)
            }
        }
        .background(GeometryReader { g in
            Color.clear.onAppear { breite = g.size.width }.onChange(of: g.size.width) { _, b in breite = b }
        })
        .background(Palette.grund.ignoresSafeArea())
        .navigationTitle("Dein Tag")
        .toolbar {
            ToolbarItem { Button { modulOeffnen(.heute) } label: { Label("Jetzt", systemImage: "chevron.left") }.help("Zurück zu Jetzt") }
            ToolbarItem { Button { modulOeffnen(.tafel) } label: { Label("Tafel", systemImage: "rectangle.inset.filled.and.person.filled").labelStyle(.titleAndIcon) } }
            ToolbarItem(placement: .primaryAction) {
                Button { erledigtZeigen = true } label: { Label("Erledigt", systemImage: "checkmark").labelStyle(.titleAndIcon) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .onAppear {
            if let s = store.laufendeStunde() ?? store.nochHeute().first, !s.alleKlassen.contains(where: { $0.uuidString == klasseID }) {
                klasseID = s.klasse.uuidString
            }
        }
        .onChange(of: klasseID) { gewaehlt = nil }
        .sheet(isPresented: $erledigtZeigen) {
            ErledigtBlatt { h in
                if let h {
                    klasseID = h.klasse.uuidString
                    // Nach dem Klassenwechsel setzen, sonst löscht der Wechsel die Auswahl wieder.
                    DispatchQueue.main.async { gewaehlt = [h.id] }
                }
            }
        }
    }

    // MARK: Kontrolle

    @ViewBuilder private var kontrolle: some View {
        VStack(alignment: .leading, spacing: 14) {
            if klassen.count > 1 {
                Picker("Klasse", selection: Binding(get: { klasse?.id.uuidString ?? "" }, set: { klasseID = $0 })) {
                    ForEach(klassen) { Text($0.name).tag($0.id.uuidString) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(maxWidth: CGFloat(klassen.count) * 110)
            }
            if let k = klasse {
                let alle = auswahl(k), has = aktive(alle)
                Karte(titel: "Hausaufgabenkontrolle \(k.name)", symbol: "checklist") {
                    if alle.isEmpty {
                        Text("Für heute ist in dieser Klasse nichts fällig.").foregroundStyle(.secondary)
                    } else {
                        HausaufgabenChips(hausaufgaben: alle, gewaehlt: Set(has.map(\.id))) { h in
                            var g = Set(has.map(\.id))
                            if g.contains(h.id) { g.remove(h.id) } else { g.insert(h.id) }
                            withAnimation(.snappy) { gewaehlt = g }
                        }
                        if has.isEmpty {
                            Text("Wähle oben eine oder mehrere Hausaufgaben.").foregroundStyle(.secondary)
                        } else {
                            fortschritt(k, has)
                            KontrollKacheln(klasse: k, hausaufgaben: has)
                        }
                    }
                }
            }
        }
    }

    private func fortschritt(_ k: Klasse, _ has: [Hausaufgabe]) -> some View {
        let kinder = k.schuelerSortiert.filter { s in has.contains { s.belegt($0.fach) } }
        let fertig = kinder.filter { s in has.filter { s.belegt($0.fach) }.allSatisfy { $0.hatVorgezeigt(s.id) } }.count
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(fertig) von \(kinder.count) \(has.count > 1 ? "vollständig" : "vorgezeigt")").font(.headline.monospacedDigit())
                if has.count > 1 {
                    Text("Tipp auf den Namen hakt alle gewählten ab, ein kleiner Kreis nur diese eine.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            Button("Alle haben sie", systemImage: "checkmark") { store.alleVorgezeigt(has) }.buttonStyle(.bordered)
        }
    }

    // MARK: To-do und Rest des Tages

    private var todo: some View {
        let heute = Tag.start(Date())
        let liste = store.doc.aufgaben.aktiv
            .filter { (!$0.erledigt || geradeErledigt.contains($0.id)) && ($0.faellig.map { Tag.start($0) <= heute } ?? true) }
            .sorted { ($0.faellig ?? .distantFuture) < ($1.faellig ?? .distantFuture) }
        return Karte(titel: "To-do heute", symbol: "checkmark.square") {
            if liste.isEmpty { Text("Nichts offen.").foregroundStyle(.secondary) }
            ForEach(liste) { a in
                Button {
                    var n = a
                    n.erledigt.toggle()
                    store.speichere(n, in: \.aufgaben)
                    guard n.erledigt else { geradeErledigt.remove(a.id); return }
                    geradeErledigt.insert(a.id)
                    Task {
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        _ = withAnimation { geradeErledigt.remove(a.id) }
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: a.erledigt ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(Palette.kupfer)
                        Text(a.text).strikethrough(a.erledigt).foregroundStyle(a.erledigt ? .secondary : .primary)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 40).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            TextField("Neues To-do", text: $neuesTodo)
                .textFieldStyle(.plain)
                .padding(.horizontal, 12).frame(minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
                .onSubmit {
                    let t = neuesTodo.trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty else { return }
                    store.speichere(Aufgabe(text: t), in: \.aufgaben)
                    neuesTodo = ""
                }
            if store.klassen.contains(where: { $0.klassenleitung == true }) {
                Divider()
                BelehrungenKachel()
            }
        }
    }

    private var restDesTages: some View {
        let min = Tag.minutenSeitMitternacht()
        let stunden = store.nochHeute().map { (Schuljahr.stunden[$0.stunde].beginn, "\(store.klassenNamen($0.alleKlassen)) · \($0.fachText)") }
        let aufsichten = store.aufsichten(am: Date()).filter { $0.pause > min }.map { ($0.pause, "Aufsicht \($0.ort)") }
        let zeilen = (stunden + aufsichten).sorted { $0.0 < $1.0 }
        return Karte(titel: "Heute noch", symbol: "calendar") {
            if zeilen.isEmpty {
                Text(Schuljahr.istSchultag(Date()) ? "Unterricht vorbei." : "Heute ist kein Unterricht.").foregroundStyle(.secondary)
            }
            ForEach(zeilen, id: \.0) { z in
                HStack(spacing: 12) {
                    Text(Schuljahr.zeit(z.0)).monospacedDigit().foregroundStyle(.secondary).frame(width: 48, alignment: .leading)
                    Text(z.1).fontWeight(.medium).lineLimit(1)
                }
            }
        }
    }
}

// MARK: - Erledigt

/// „Für heute erledigt?“: Stand jeder Hausaufgabe, fehlende Themen und offene To-dos.
struct ErledigtBlatt: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modulOeffnen) private var modulOeffnen
    /// Nur die Kontrolle dieser Klasse (aus dem Bereich Hausaufgaben geöffnet).
    var nurKlasse: UUID?
    /// Zur Kontrolle dieser Hausaufgabe springen; nil = nur schließen.
    let kontrollieren: (Hausaufgabe?) -> Void
    /// Angefangene Kontrollen, bei denen „Ja, fertig“ gewählt wurde.
    @State private var dochFertig: Set<UUID> = []

    init(nurKlasse: UUID? = nil, kontrollieren: @escaping (Hausaufgabe?) -> Void) {
        self.nurKlasse = nurKlasse
        self.kontrollieren = kontrollieren
    }

    private var hausaufgaben: [Hausaufgabe] {
        let offen = store.offeneKontrollen(klasse: nurKlasse)
        let ids = Set(offen.map(\.id))
        return offen + store.doc.hausaufgaben.aktiv.filter {
            Tag.gleich($0.faellig, Date()) && (nurKlasse == nil || $0.klasse == nurKlasse) && !ids.contains($0.id)
        }
        .sorted { (store.klassenName($0.klasse), $0.fach) < (store.klassenName($1.klasse), $1.fach) }
    }

    private func wirdEingetragen(_ h: Hausaufgabe) -> Bool {
        guard h.kontrolliert != true, h.ausgelassen != true else { return false }
        switch h.stand(store.haKinder(h)) {
        case .fertig: return true
        case .teilweise: return dochFertig.contains(h.id)
        case .leer: return false
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                let has = hausaufgaben
                Section {
                    if has.isEmpty { Text("Keine Hausaufgaben zu kontrollieren.").foregroundStyle(.secondary) }
                    ForEach(has) { zeile($0) }
                } header: { Text("Hausaufgaben") } footer: {
                    if has.contains(where: { $0.ausgelassen != true && $0.stand(store.haKinder($0)) != .leer }) {
                        Text("Tippe ein Kind an, wenn die Hausaufgabe bei ihm nicht zählen soll.")
                    }
                }
                if nurKlasse == nil { tagesende }
            }
            .formStyle(.grouped)
            .navigationTitle("Für heute erledigt?")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Noch nicht") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Erledigt") {
                        let fertig = hausaufgaben.filter(wirdEingetragen)
                        store.kontrolleAbschliessen(fertig)
                        store.zeigeHinweis(fertig.isEmpty ? "Erledigt" : "Erledigt, vergessene Hausaufgaben stehen in der Akte")
                        dismiss()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 560, idealWidth: 620, minHeight: 520, idealHeight: 640)
        #endif
    }

    // MARK: Hausaufgaben

    @ViewBuilder private func zeile(_ h: Hausaufgabe) -> some View {
        let kinder = store.haKinder(h)
        let stand = h.stand(kinder), fertig = h.kontrolliert == true
        let fehlt = kinder.filter { !h.hatVorgezeigt($0.id) }
        let vergessen = fehlt.filter { !h.istAusgenommen($0.id) }.count
        let name = "\(store.klassenName(h.klasse)) \(h.fach)" + (Tag.gleich(h.faellig, Date()) ? "" : ", fällig \(Tag.relativ(h.faellig))")
        VStack(alignment: .leading, spacing: 10) {
            if h.ausgelassen == true {
                kopf(true, "\(name): ausgelassen", "Es wird niemand eingetragen.")
                Button("Doch kontrollieren") { kontrollieren(h); dismiss() }.buttonStyle(.bordered)
            } else if !fertig && stand == .leer {
                kopf(false, "\(name): nicht kontrolliert", h.text + "\nEs wird niemand als „vergessen“ eingetragen.")
                HStack {
                    Button("Kontrollieren") { kontrollieren(h); dismiss() }
                    Button("Auslassen") { store.kontrolleAuslassen(h.id) }
                }
                .buttonStyle(.bordered)
            } else if !fertig && stand == .teilweise && !dochFertig.contains(h.id) {
                kopf(false, "\(name): nur \(kinder.count - fehlt.count) von \(kinder.count) abgehakt",
                     "Wird noch nicht eingetragen. Bist du mit der Kontrolle fertig?")
                HStack {
                    Button("Weiter kontrollieren") { kontrollieren(h); dismiss() }
                    Button("Ja, fertig") { withAnimation { _ = dochFertig.insert(h.id) } }
                }
                .buttonStyle(.bordered)
            } else {
                kopf(true, "\(name): " + (vergessen == 0 ? "niemand vergessen" : "\(vergessen) vergessen"),
                     h.text + (fertig ? "\nSteht schon in der Akte. Änderungen gelten sofort." : ""))
                if !fehlt.isEmpty {
                    FlussLayout(abstand: 8) {
                        ForEach(fehlt) { s in
                            let zaehlt = !h.istAusgenommen(s.id)
                            Button { store.ausnehmenUmschalten(h.id, s.id) } label: {
                                Text("\(s.vorname) \(s.nachname.prefix(1)).")
                                    .strikethrough(!zaehlt)
                                    .foregroundStyle(zaehlt ? Color.primary : Color.secondary)
                                    .padding(.horizontal, 14).frame(minHeight: 40)
                                    .background(Capsule().fill(zaehlt ? Palette.terrakotta.opacity(0.14) : Color.primary.opacity(0.05)))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(s.vorname) \(s.nachname), \(zaehlt ? "vergessen" : "zählt nicht")")
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func kopf(_ ok: Bool, _ titel: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle").foregroundStyle(ok ? Palette.salbei : Color.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(titel).fontWeight(.semibold)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Themen und To-dos

    @ViewBuilder private var tagesende: some View {
        let min = Tag.minutenSeitMitternacht()
        let gehalten = store.unterricht(am: Date()).filter { !$0.ausgefallen && Schuljahr.stunden[$0.stunde].beginn <= min }
        let ohneThema = gehalten.filter { $0.thema.trimmingCharacters(in: .whitespaces).isEmpty }
        let offen = store.doc.aufgaben.aktiv.filter { !$0.erledigt && ($0.faellig.map { Tag.start($0) <= Tag.start(Date()) } ?? true) }.count
        let rest = store.nochHeute().count
        Section {
            if ohneThema.isEmpty {
                kopf(true, gehalten.isEmpty ? "Noch keine Stunde gehalten" : "Alle Themen eingetragen", "Steht so im Lehrnachweis.")
            } else {
                kopf(false, ohneThema.count == 1 ? "Ein Thema fehlt" : "\(ohneThema.count) Themen fehlen",
                     ohneThema.map { "\($0.stunde + 1). Stunde, \(store.klassenNamen($0.alleKlassen)) \($0.fachText)" }.joined(separator: "\n"))
                Button("Nachtragen") { dismiss(); modulOeffnen(.unterricht) }.buttonStyle(.bordered)
            }
            if offen > 0 { kopf(false, offen == 1 ? "1 To-do offen" : "\(offen) To-dos offen", "Bleibt für morgen stehen.") }
        } header: { Text("Tagesende") } footer: {
            if rest > 0 {
                Text((rest == 1 ? "Es folgt noch 1 Stunde." : "Es folgen noch \(rest) Stunden.") + " Was du später kontrollierst, trägst du danach mit „Erledigt“ ein.")
            }
        }
    }
}
