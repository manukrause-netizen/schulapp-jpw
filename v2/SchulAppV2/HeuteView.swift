import SwiftUI

/// Startseite aus gleich großen Kacheln: Tag mit Countdown und nächster Stunde, Stunden und Aufsichten,
/// Hausaufgaben heute, schnelle Schülerbeobachtung, Proben, Termine, To-dos und auf Wunsch Modulkacheln.
struct HeuteView: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @State private var neuesTodo = ""
    /// Gerade abgehakte To-dos bleiben kurz sichtbar und verschwinden dann.
    @State private var geradeErledigt: Set<UUID> = []
    @State private var jetzt = Date()
    @State private var anpassen = false

    /// Inhaltskacheln. Dazu kommt für jedes Modul aus dem Modul-Register (RootView.Item.module)
    /// ohne eigene Inhaltskachel eine Modulkachel, neue Module erscheinen also automatisch unter „Anpassen“.
    enum KarteTyp: String, CaseIterable {
        case tag, stunden, hausaufgaben, beobachtung, proben, termine, todo
        var name: String {
            switch self {
            case .tag: return "Datum und Countdown"
            case .stunden: return "Stunden heute"
            case .hausaufgaben: return "Hausaufgaben heute"
            case .beobachtung: return "Schnelle Schülerbeobachtung"
            case .proben: return "Proben"
            case .termine: return "Termine heute"
            case .todo: return "To-dos"
            }
        }
        var symbol: String {
            switch self {
            case .tag: return "hourglass"
            case .stunden: return "clock"
            case .hausaufgaben: return "pencil.and.list.clipboard"
            case .beobachtung: return "eye"
            case .proben: return "doc.text.magnifyingglass"
            case .termine: return "calendar"
            case .todo: return "checklist"
            }
        }
        /// Modul, das sich über den Kacheltitel öffnet.
        var modul: RootView.Item? {
            switch self {
            case .stunden: return .unterricht
            case .hausaufgaben: return .hausaufgaben
            case .beobachtung: return .schueler
            case .proben: return .proben
            case .termine: return .kalender
            case .tag, .todo: return nil
            }
        }
    }

    /// Eine Kachel auf „Heute“: Inhaltskachel oder Modulkachel.
    enum Kachel: Hashable {
        case inhalt(KarteTyp)
        case modul(RootView.Item)

        static let modulPraefix = "modul."
        var id: String {
            switch self {
            case .inhalt(let k): return k.rawValue
            case .modul(let m): return Self.modulPraefix + m.rawValue
            }
        }
        init?(id: String) {
            if id.hasPrefix(Self.modulPraefix) {
                guard let m = RootView.Item(rawValue: String(id.dropFirst(Self.modulPraefix.count))),
                      RootView.Item.module.contains(m), !RootView.Item.mitHeuteKarte.contains(m) else { return nil }
                self = .modul(m)
            } else {
                guard let k = KarteTyp(rawValue: id) else { return nil }
                self = .inhalt(k)
            }
        }
        var name: String {
            switch self {
            case .inhalt(let k): return k.name
            case .modul(let m): return "Modul \(m.rawValue)"
            }
        }
        var symbol: String {
            switch self {
            case .inhalt(let k): return k.symbol
            case .modul(let m): return m.symbol
            }
        }
        var istModul: Bool { if case .modul = self { return true } else { return false } }

        /// Alle verfügbaren Kacheln in der Standardreihenfolge.
        static var alle: [Kachel] {
            KarteTyp.allCases.map(Kachel.inhalt)
                + RootView.Item.module.filter { !RootView.Item.mitHeuteKarte.contains($0) }.map(Kachel.modul)
        }
    }

    /// Ausgeblendet: Inhaltskacheln stehen in heuteAus, Modulkacheln sind aus, solange sie nicht in heuteAn stehen.
    private var ausgeblendet: Set<String> {
        let e = store.doc.einstellungen
        let an = Set(e.heuteAn ?? [])
        return Set(e.heuteAus ?? []).union(Kachel.alle.filter { $0.istModul && !an.contains($0.id) }.map(\.id))
    }

    private var karten: [Kachel] {
        let aus = ausgeblendet
        return ReihenfolgeAnpassen.ordnen(Kachel.alle.map(\.id), gespeichert: store.doc.einstellungen.heuteReihenfolge)
            .filter { !aus.contains($0) }.compactMap(Kachel.init(id:))
    }

    @ViewBuilder private func karte(_ k: Kachel) -> some View {
        switch k {
        case .inhalt(let typ):
            switch typ {
            case .tag: kopf
            case .stunden: stundenKarte
            case .hausaufgaben:
                Karte(titel: typ.name, symbol: typ.symbol, hoehe: kachelHoehe, oeffnen: oeffner(typ)) {
                    HausaufgabenHeuteKachel(heute: heute)
                }
            case .beobachtung:
                Karte(titel: typ.name, symbol: typ.symbol, hoehe: kachelHoehe, oeffnen: oeffner(typ)) {
                    SchnelleBeobachtungKachel(jetzt: jetzt)
                }
            case .proben: probenKarte
            case .termine: termineKarte
            case .todo: todoKarte
            }
        case .modul(let m):
            Karte(hoehe: kachelHoehe, scrollt: false) { ModulKachel(modul: m, heute: heute) }
        }
    }

    private func oeffner(_ typ: KarteTyp) -> (() -> Void)? {
        guard let m = typ.modul else { return nil }
        return { modulOeffnen(m) }
    }

    @Environment(\.modulOeffnen) private var modulOeffnen
    /// Gleiche Höhe für alle Kacheln; wächst mit der Schriftgröße.
    @ScaledMetric(relativeTo: .body) private var kachelHoehe: CGFloat = 280
    /// Jahrgangsstufe aus dem Modul Probentermine (0 = alle abonnierten).
    @AppStorage("v2.probenJahrgang") private var probenJahrgang = 0

    private var heute: Date { Tag.start(jetzt) }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 16)], spacing: 16) {
                ForEach(karten, id: \.self) { karte($0) }
            }
            .padding()
        }
        .navigationTitle("Heute")
        .toolbar {
            Button { anpassen = true } label: { Label("Anpassen", systemImage: "slider.horizontal.3") }
                .help("Kacheln ein-/ausblenden und sortieren")
        }
        .sheet(isPresented: $anpassen) {
            let standardAus = Set(Kachel.alle.filter(\.istModul).map(\.id))
            ReihenfolgeAnpassen(titel: "Heute anpassen",
                                eintraege: Kachel.alle.map { .init(id: $0.id, name: $0.name, symbol: $0.symbol) },
                                reihenfolge: ReihenfolgeAnpassen.ordnen(Kachel.alle.map(\.id), gespeichert: store.doc.einstellungen.heuteReihenfolge),
                                aus: ausgeblendet,
                                standardAus: standardAus) { r, a in
                let aus = Set(a)
                store.aendern { d in
                    d.einstellungen.heuteReihenfolge = r
                    d.einstellungen.heuteAus = a.filter { !$0.hasPrefix(Kachel.modulPraefix) }
                    d.einstellungen.heuteAn = Kachel.alle.filter { $0.istModul && !aus.contains($0.id) }.map(\.id)
                    d.einstellungen.geaendert = Date()
                }
            }
        }
        .task(id: store.doc.einstellungen.aktiveAbos) { await abo.laden(store.doc.einstellungen.aktiveAbos) }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                jetzt = Date()
            }
        }
    }

    // MARK: Karten

    private var kopf: some View {
        Karte(hoehe: kachelHoehe) {
            VStack(alignment: .leading, spacing: 6) {
                Text(jetzt.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(Locale(identifier: "de_DE"))))
                    .font(.title2.bold())
                if let f = Schuljahr.ferien(am: heute) {
                    Label("\(f.name) bis \(Tag.relativ(f.bis))", systemImage: "sun.max.fill").foregroundStyle(.green)
                } else if let f = Schuljahr.naechsteFerien(ab: heute) {
                    let n = Schuljahr.schultage(bis: f.von, ab: heute)
                    Label("Noch \(n) Schultag\(n == 1 ? "" : "e") bis \(f.name == "Buß- und Bettag" ? "zum Buß- und Bettag" : "zu den \(f.name)")",
                          systemImage: "hourglass")
                        .foregroundStyle(.secondary)
                }
                if let n = jetztOderNaechste {
                    let s = n.stunde
                    Divider().padding(.vertical, 4)
                    Text(n.titel).font(.caption.bold()).foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(s.fach)).frame(width: 4, height: 36)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(s.stunde + 1). Stunde · \(store.klassenNamen(s.alleKlassen)) · \(s.fachText)").font(.headline)
                            let z = Schuljahr.stunden[s.stunde]
                            Text("\(Schuljahr.zeit(z.beginn))–\(Schuljahr.zeit(z.ende))\(s.raum.isEmpty ? "" : " · " + s.raum)\(s.thema.isEmpty ? "" : " · " + s.thema)")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                }
            }
        }
    }

    /// Laufende oder nächste Stunde heute (ohne ausgefallene).
    private var jetztOderNaechste: (titel: String, stunde: Unterricht)? {
        let min = Tag.minutenSeitMitternacht(jetzt)
        let stunden = store.unterricht(am: heute).filter { !$0.ausgefallen }
        if let s = stunden.first(where: { let z = Schuljahr.stunden[$0.stunde]; return z.beginn <= min && min < z.ende }) {
            return ("JETZT", s)
        }
        if let s = stunden.filter({ Schuljahr.stunden[$0.stunde].beginn > min }).min(by: { $0.stunde < $1.stunde }) {
            return ("ALS NÄCHSTES", s)
        }
        return nil
    }

    /// Zeile der Karte „Stunden heute“: Unterrichtsstunde oder Pausenaufsicht, nach Uhrzeit sortiert.
    private enum HeuteZeile: Identifiable {
        case stunde(Unterricht)
        case aufsicht(Aufsicht)
        var id: String {
            switch self {
            case .stunde(let u): return "s" + u.id
            case .aufsicht(let a): return "a" + a.id.uuidString
            }
        }
        var beginn: Int {
            switch self {
            case .stunde(let u): return Schuljahr.stunden[u.stunde].beginn
            case .aufsicht(let a): return a.pause
            }
        }
    }

    private var stundenKarte: some View {
        let zeilen = (store.unterricht(am: heute).map(HeuteZeile.stunde) + store.aufsichten(am: heute).map(HeuteZeile.aufsicht))
            .sorted { $0.beginn < $1.beginn }
        let min = Tag.minutenSeitMitternacht(jetzt)
        return Karte(titel: "Stunden heute", symbol: "clock", hoehe: kachelHoehe, oeffnen: oeffner(.stunden)) {
            if zeilen.isEmpty {
                Text(Schuljahr.istSchultag(heute) ? "Im Stundenplan steht heute nichts." : "Heute ist kein Unterricht.")
                    .foregroundStyle(.secondary)
            }
            ForEach(zeilen) { zeile in
                switch zeile {
                case .stunde(let s): stundenZeile(s, min: min)
                case .aufsicht(let a): aufsichtsZeile(a, min: min)
                }
            }
        }
    }

    private func stundenZeile(_ s: Unterricht, min: Int) -> some View {
        let z = Schuljahr.stunden[s.stunde]
        let laeuft = z.beginn <= min && min < z.ende
        return HStack(spacing: 10) {
            Text("\(s.stunde + 1).").font(.headline).frame(width: 26)
            RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(s.fach)).frame(width: 4, height: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text("\(store.klassenNamen(s.alleKlassen)) · \(s.fachText)").fontWeight(laeuft ? .semibold : .regular)
                    .strikethrough(s.ausgefallen)
                Text("\(Schuljahr.zeit(z.beginn))–\(Schuljahr.zeit(z.ende))\(s.raum.isEmpty ? "" : " · " + s.raum)\(s.ausgefallen ? " · fällt aus" : (s.thema.isEmpty ? "" : " · " + s.thema))")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if laeuft { Text("jetzt").font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Color.accentColor.opacity(0.15))) }
        }
        .opacity(min >= z.ende ? 0.5 : 1)
    }

    private func aufsichtsZeile(_ a: Aufsicht, min: Int) -> some View {
        let pa = Schuljahr.pausen.first { $0.beginn == a.pause }
        let ende = pa?.ende ?? a.pause + 15
        let laeuft = a.pause <= min && min < ende
        return HStack(spacing: 10) {
            Image(systemName: "eye.fill").foregroundStyle(.orange).frame(width: 26)
            RoundedRectangle(cornerRadius: 2).fill(Color.orange).frame(width: 4, height: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text("Aufsicht · \(a.titel)").fontWeight(laeuft ? .semibold : .regular)
                Text("\(pa?.name ?? "Pause") \(Schuljahr.zeit(a.pause))–\(Schuljahr.zeit(ende))\(a.notiz.map { " · " + $0 } ?? "")")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if laeuft { Text("jetzt").font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Color.orange.opacity(0.15))) }
        }
        .opacity(min >= ende ? 0.5 : 1)
    }

    private var probenKarte: some View {
        let bis = Tag.plus(heute, 15)
        let p = store.probenZeilen(abo: abo, jahrgang: probenJahrgang == 0 ? nil : probenJahrgang).filter { $0.datum >= heute && $0.datum < bis }
        return Karte(titel: "Proben in den nächsten 2 Wochen" + (probenJahrgang == 0 ? "" : " · Jgst. \(probenJahrgang)"), symbol: "doc.text.magnifyingglass", hoehe: kachelHoehe, oeffnen: oeffner(.proben)) {
            if p.isEmpty { Text("Keine Proben geplant.").foregroundStyle(.secondary) }
            ForEach(p) { x in
                HStack {
                    Text(x.titel).fontWeight(.medium).lineLimit(1)
                    Text(x.klasse).foregroundStyle(.secondary)
                    Spacer()
                    Text(Tag.relativ(x.datum)).font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var termineKarte: some View {
        let eigene = store.doc.termine.aktiv.filter { $0.findetStatt(am: heute) }
        // Nur Kategorien, die im Kalender unter „Einstellungen“ eingeschaltet sind.
        let aktiv = Set(store.doc.einstellungen.aktiveAbos.filter { !$0.istProbe }.map(\.name))
        let sm = abo.ereignisse(am: heute).filter { !$0.istProbe && aktiv.contains($0.kategorie) }
        return Karte(titel: "Termine heute", symbol: "calendar", hoehe: kachelHoehe, oeffnen: oeffner(.termine)) {
            if eigene.isEmpty && sm.isEmpty { Text("Keine Termine.").foregroundStyle(.secondary) }
            ForEach(eigene) { t in
                HStack {
                    Text(t.uhrzeit.map { $0.formatted(date: .omitted, time: .shortened) } ?? "ganztags")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 60, alignment: .leading)
                    Text(t.titel)
                }
            }
            ForEach(sm) { e in
                HStack {
                    Text(e.ganztags ? "ganztags" : e.beginn.formatted(date: .omitted, time: .shortened))
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 60, alignment: .leading)
                    Text(e.titel)
                    Spacer()
                    Image(systemName: "building.columns").font(.caption).foregroundStyle(.orange).help("Schulmanager")
                }
            }
        }
    }

    private var todoKarte: some View {
        let offen = store.doc.aufgaben.aktiv.filter { !$0.erledigt || geradeErledigt.contains($0.id) }
        return Karte(titel: "To-dos", symbol: "checklist", hoehe: kachelHoehe) {
            ForEach(offen) { a in
                HStack {
                    Button {
                        var n = a; n.erledigt.toggle(); store.speichere(n, in: \.aufgaben)
                        if n.erledigt {
                            geradeErledigt.insert(a.id)
                            Task {
                                try? await Task.sleep(nanoseconds: 1_200_000_000)
                                _ = withAnimation { geradeErledigt.remove(a.id) }
                            }
                        } else { geradeErledigt.remove(a.id) }
                    } label: {
                        Image(systemName: a.erledigt ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(a.erledigt ? Color.accentColor : .secondary)
                            .font(.title3)
                    }
                    .buttonStyle(.plain)
                    Text(a.text).strikethrough(a.erledigt).foregroundStyle(a.erledigt ? .secondary : .primary)
                    Spacer()
                }
                .contextMenu {
                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(a, in: \.aufgaben) }
                }
            }
            TextField("Neues To-do", text: $neuesTodo)
                .onSubmit {
                    let t = neuesTodo.trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty else { return }
                    store.speichere(Aufgabe(text: t), in: \.aufgaben)
                    neuesTodo = ""
                }
        }
    }
}

/// Karte im Stil der Apple-Widgets. Mit `hoehe` sind alle Karten gleich groß;
/// was nicht hineinpasst, scrollt innerhalb der Karte.
struct Karte<Inhalt: View>: View {
    var titel: String?
    var symbol: String?
    var hoehe: CGFloat?
    var scrollt = true
    /// Antippen des Titels öffnet das zugehörige Modul.
    var oeffnen: (() -> Void)?
    @ViewBuilder var inhalt: Inhalt

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let titel {
                if let oeffnen {
                    Button(action: oeffnen) {
                        HStack {
                            Label(titel, systemImage: symbol ?? "circle")
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.bold())
                        }
                        .font(.headline).foregroundStyle(.secondary)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("\(titel) öffnen")
                } else {
                    Label(titel, systemImage: symbol ?? "circle").font(.headline).foregroundStyle(.secondary)
                }
            }
            if hoehe != nil && scrollt {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) { inhalt }
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
            } else {
                inhalt
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: hoehe, alignment: .top)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.background.secondary))
    }
}
