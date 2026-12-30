import SwiftUI

/// Startseite aus Kacheln (Höhe nach Inhalt, Sortieren durch Ziehen im Bearbeitungsmodus): Tag mit Countdown und nächster Stunde, Stunden und Aufsichten,
/// Hausaufgaben heute, schnelle Schülerbeobachtung, offene Listen, Belehrungen, Proben, Termine und To-dos.
struct HeuteView: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @Environment(\.modulOeffnen) private var modulOeffnen
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif
    @AppStorage(ModulleisteWahl.schluessel) private var leisteImmer = false
    @State private var neuesTodo = ""
    /// „Neue Hausaufgabe“ im Banner
    @State private var neueHA: Hausaufgabe?
    @State private var erledigtZeigen = false
    @Environment(\.sucheOeffnen) private var sucheOeffnen
    /// Gerade abgehakte To-dos bleiben kurz sichtbar und verschwinden dann.
    @State private var geradeErledigt: Set<UUID> = []
    @State private var jetzt: Date = {
        #if DEBUG
        // Für Screenshots: Uhrzeit per Startargument „-demo.uhrzeit 10:05“.
        if let u = UserDefaults.standard.string(forKey: "demo.uhrzeit"), let h = Int(u.prefix(2)), let m = Int(u.suffix(2)) {
            return Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: Date()) ?? Date()
        }
        #endif
        return Date()
    }()
    /// Bearbeitungsmodus: Kacheln ziehen zum Sortieren, ⊖ zum Ausblenden, unten wieder einblenden.
    @State private var bearbeiten = false
    /// Jahrgangsstufe aus dem Modul Probentermine (0 = alle abonnierten).
    @AppStorage("v2.probenJahrgang") private var probenJahrgang = 0

    /// Kacheln der Startseite. Nur Module mit Inhalt oder Handlungsmöglichkeit (keine reinen Links).
    /// Bekommt ein Modul eine Kachel, hier einen Fall mit `modul` ergänzen: Er erscheint dann
    /// automatisch auf „Heute“ (neue Kacheln werden hinten angehängt).
    enum KarteTyp: String, CaseIterable {
        case tag, stunden, hausaufgaben, beobachtung, listen, belehrungen, proben, termine, todo, mail, schulmanager, links
        var name: String {
            switch self {
            case .tag: return "Datum und Countdown"
            case .stunden: return "Stunden heute"
            case .hausaufgaben: return "Hausaufgaben heute"
            case .beobachtung: return "Schnelle Schülerbeobachtung"
            case .listen: return "Offene Listen"
            case .belehrungen: return "Belehrungen"
            case .proben: return "Proben"
            case .termine: return "Termine heute"
            case .todo: return "To-dos"
            case .mail: return "Neue Mails"
            case .schulmanager: return "Schulmanager-Nachrichten"
            case .links: return "Direktlinks"
            }
        }
        /// Gedeckte Akzentfarbe für Symbol und Titel der Kachel.
        var farbe: Color {
            switch self {
            case .tag: return Palette.terrakotta
            case .stunden: return Palette.graublau
            case .hausaufgaben: return Palette.flieder
            case .beobachtung: return Palette.salbei
            case .listen: return Palette.altrosa
            case .belehrungen: return Palette.senf
            case .proben: return Palette.indigo
            case .termine: return Palette.terrakotta
            case .todo: return Palette.kupfer
            case .mail: return Palette.himmel
            case .schulmanager: return Palette.petrol
            case .links: return Palette.blau
            }
        }
        var symbol: String {
            switch self {
            case .tag: return "hourglass"
            case .stunden: return "clock"
            case .hausaufgaben: return "pencil.and.list.clipboard"
            case .beobachtung: return "eye"
            case .listen: return "checklist.checked"
            case .belehrungen: return "megaphone"
            case .proben: return "doc.text.magnifyingglass"
            case .termine: return "calendar"
            case .todo: return "checkmark.square"
            case .mail: return "envelope.badge"
            case .schulmanager: return "bubble.left.and.bubble.right"
            case .links: return "link"
            }
        }
        /// Modul, das sich über den Kacheltitel öffnet.
        var modul: RootView.Item? {
            switch self {
            case .stunden: return .unterricht
            case .hausaufgaben: return .hausaufgaben
            case .beobachtung: return .schueler
            case .listen: return .listen
            case .belehrungen: return .belehrungen
            case .proben: return .proben
            case .termine: return .kalender
            case .mail: return .mail
            case .schulmanager: return .schulmanager
            case .tag, .todo, .links: return nil
            }
        }
    }

    private var ausgeblendet: Set<String> { Set(store.doc.einstellungen.heuteAus ?? []) }

    private var karten: [KarteTyp] {
        let aus = ausgeblendet
        return ReihenfolgeAnpassen.ordnen(KarteTyp.allCases.map(\.rawValue), gespeichert: store.doc.einstellungen.heuteReihenfolge)
            .filter { !aus.contains($0) }.compactMap(KarteTyp.init(rawValue:))
    }

    /// Breite Kacheln (2 Spalten) wie im Designvorschlag; die Höhe richtet sich weiter nach dem Inhalt (Wunsch Manu 14.12.).
    private func spalten(_ k: KarteTyp) -> Int {
        switch k {
        case .stunden, .hausaufgaben, .beobachtung: return 2
        default: return 1
        }
    }

    /// Kompakte Darstellung wie in Widgets (Wunsch Manu 14.12.): wenige Einträge, Termine nur heute,
    /// Schülerbeobachtung mit Klassen- und Schülerauswahl als Dropdown. Gilt auf iPad und Mac.
    private func groesse(_ k: KarteTyp) -> KachelGroesse {
        switch k {
        case .stunden, .hausaufgaben: return .breit
        default: return .klein
        }
    }

    private static let de = Locale(identifier: "de_DE")

    private func ausblenden(_ k: KarteTyp) {
        withAnimation {
            store.aendern { d in
                d.einstellungen.heuteAus = Array(Set(d.einstellungen.heuteAus ?? []).union([k.rawValue]))
                d.einstellungen.geaendert = Date()
            }
        }
    }

    private func einblenden(_ k: KarteTyp) {
        withAnimation {
            store.aendern { d in
                d.einstellungen.heuteAus = (d.einstellungen.heuteAus ?? []).filter { $0 != k.rawValue }
                d.einstellungen.geaendert = Date()
            }
        }
    }

    /// Gezogene Kachel vor die Zielkachel setzen.
    private func verschiebe(_ id: String, vor ziel: KarteTyp) {
        guard id != ziel.rawValue else { return }
        var r = ReihenfolgeAnpassen.ordnen(KarteTyp.allCases.map(\.rawValue), gespeichert: store.doc.einstellungen.heuteReihenfolge)
        guard let von = r.firstIndex(of: id) else { return }
        r.remove(at: von)
        let nach = r.firstIndex(of: ziel.rawValue) ?? r.count
        // Nach hinten gezogen: hinter das Ziel, sonst davor.
        r.insert(id, at: von <= nach ? min(nach + 1, r.count) : nach)
        withAnimation {
            store.aendern { d in
                d.einstellungen.heuteReihenfolge = r
                d.einstellungen.geaendert = Date()
            }
        }
    }

    @ViewBuilder private func karte(_ typ: KarteTyp) -> some View {
        switch typ {
        case .tag: kopf(groesse(typ))
        case .stunden: stundenKarte(groesse(typ))
        case .hausaufgaben:
            Karte(titel: typ.name, symbol: typ.symbol, oeffnen: oeffner(typ)) { HausaufgabenHeuteKachel(heute: heute) }
        case .beobachtung:
            Karte(titel: typ.name, symbol: typ.symbol, oeffnen: oeffner(typ)) { SchnelleBeobachtungKachel(jetzt: jetzt) }
        case .listen:
            Karte(titel: typ.name, symbol: typ.symbol, oeffnen: oeffner(typ)) { OffeneListenKachel() }
        case .belehrungen:
            Karte(titel: "Belehrungen jetzt", symbol: typ.symbol, oeffnen: oeffner(typ)) { BelehrungenKachel() }
        case .proben: probenKarte(groesse(typ))
        case .termine: termineKarte(groesse(typ))
        case .todo: todoKarte(groesse(typ))
        case .mail:
            Karte(titel: typ.name, symbol: typ.symbol, oeffnen: oeffner(typ)) { NeueMailsKachel { modulOeffnen(.mail) } }
        case .schulmanager:
            Karte(titel: typ.name, symbol: typ.symbol, oeffnen: oeffner(typ)) { SchulmanagerNachrichtenKachel() }
        case .links:
            Karte(titel: typ.name, symbol: typ.symbol) { DirektlinksKachel() }
        }
    }

    private func oeffner(_ typ: KarteTyp) -> (() -> Void)? {
        guard let m = typ.modul else { return nil }
        return { modulOeffnen(m) }
    }

    private var heute: Date { Tag.start(jetzt) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
            kopfzeile
            if Stil.aktuell.jetztKarteFlaeche != nil && !bearbeiten { jetztKarte }
            KachelRaster {
                ForEach(karten, id: \.self) { k in
                    karte(k)
                        .layoutValue(key: KachelSpalten.self, value: spalten(k))
                        .environment(\.kachelGroesse, groesse(k))
                        .environment(\.kachelFarbe, Stil.aktuell == .fokus ? Color.secondary : k.farbe)
                        .modifier(KachelBearbeiten(aktiv: bearbeiten, id: k.rawValue,
                                                   ausblenden: { ausblenden(k) },
                                                   ablegen: { verschiebe($0, vor: k) }))
                        .contextMenu {
                            if !bearbeiten {
                                Button("Bearbeiten", systemImage: "wrench.and.screwdriver") { withAnimation { bearbeiten = true } }
                                Button("Ausblenden", systemImage: "eye.slash") { ausblenden(k) }
                            }
                        }
                }
            }
            .animation(.default, value: karten)

            if bearbeiten { ausgeblendeteKacheln }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 80)   // Platz für „Bearbeiten“ unten rechts
        }
        .overlay(alignment: .bottomTrailing) { bearbeitenKnopf.padding(.trailing, 24).padding(.bottom, 20) }
        .background(Palette.grund.ignoresSafeArea())
        .navigationTitle("Jetzt")
        .modifier(OhneTitelleiste())
        .sheet(item: $neueHA) { h in
            HausaufgabeBearbeiten(ha: h, istNeu: true)
                .presentationDetents([.large])
        }
        .sheet(isPresented: $erledigtZeigen) { ErledigtBlatt { h in if h != nil { modulOeffnen(.tag) } } }
        .task(id: store.doc.einstellungen.aktiveAbos) { await abo.laden(store.doc.einstellungen.aktiveAbos) }
        .task {
            while !Task.isCancelled {
                // Zur vollen Minute aktualisieren, damit „noch … Min“ stimmt.
                let sek = 60 - Calendar.current.component(.second, from: Date())
                try? await Task.sleep(nanoseconds: UInt64(sek) * 1_000_000_000)
                jetzt = Date()
            }
        }
    }

    /// Im Bearbeitungsmodus: ausgeblendete Kacheln zum Wiedereinblenden.
    private var ausgeblendeteKacheln: some View {
        let aus = KarteTyp.allCases.filter { ausgeblendet.contains($0.rawValue) }
        return VStack(alignment: .leading, spacing: 10) {
            Text("Ziehe eine Kachel an eine andere Stelle, um sie zu verschieben. Mit ⊖ blendest du sie aus.")
                .font(.callout).foregroundStyle(.secondary)
            if !aus.isEmpty {
                Text("Ausgeblendet").font(.headline).padding(.top, 6)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], alignment: .leading, spacing: 10) {
                    ForEach(aus, id: \.self) { k in
                        Button { einblenden(k) } label: {
                            HStack {
                                Image(systemName: "plus.circle.fill").foregroundStyle(Palette.salbei).font(.title3)
                                Label(k.name, systemImage: k.symbol)
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .frame(minHeight: 44)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.background.secondary))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Karten

    /// Große Überschrift wie in Apples Apps: Datum in Kapitälchen, „Heute“, rechts „Bearbeiten“.
    private var kopfzeile: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                #if os(iOS)
                // Titelleiste ist auf „Jetzt“ ausgeblendet: Lehrerpult-Symbol für die Leiste hier oben.
                if sizeClass == .regular && !leisteImmer {
                    ModulleisteKnopf(groesse: 40).padding(.bottom, 12)
                }
                #endif
                Text(jetzt.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Self.de)).uppercased())
                    .font(.subheadline.weight(.semibold))
                    .tracking(0.3)
                    .foregroundStyle(.secondary)
                Text("Jetzt").font(Stil.aktuell.titel())
            }
            Spacer()
            HStack(spacing: 10) {
                if Stil.aktuell.jetztKarteFlaeche == nil {
                    // Designs ohne große Karte: „Tag starten“ steht hier oben.
                    Button { modulOeffnen(.tag) } label: { Label("Tag starten", systemImage: "play.fill").frame(minHeight: 32) }
                        .buttonStyle(.borderedProminent)
                }
                Button(action: sucheOeffnen) {
                    Label("Suchen oder eintragen", systemImage: "magnifyingglass")
                        .font(.callout).foregroundStyle(.secondary).lineLimit(1)
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .background(Capsule().fill(Palette.kachel))
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("Suchen oder eintragen (⌘K)")
            }
        }
    }

    /// „Bearbeiten“ schwebt unten rechts über den Kacheln (Wunsch Manu), nicht mehr neben dem Titel.
    private var bearbeitenKnopf: some View {
        Button { withAnimation { bearbeiten.toggle() } } label: {
            Text(bearbeiten ? "Fertig" : "Bearbeiten")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(bearbeiten ? Color.white : Color.primary)
                .padding(.horizontal, 18).padding(.vertical, 10)
                .background(Capsule().fill(bearbeiten ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.regularMaterial)))
                .overlay(Capsule().strokeBorder(Color.primary.opacity(bearbeiten ? 0 : 0.08)))
                .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(bearbeiten ? "Bearbeiten beenden" : "Kacheln verschieben, aus- und einblenden")
    }

    /// Datumskachel wie das Kalender-Widget: Wochentag, große Tageszahl, Countdown bis zu den Ferien.
    private func kopf(_ g: KachelGroesse) -> some View {
        Karte {
            VStack(alignment: .leading, spacing: 0) {
                Text(jetzt.formatted(.dateTime.weekday(.wide).locale(Self.de)).uppercased())
                    .font(.subheadline.weight(.bold))
                    .tracking(0.3)
                    .foregroundStyle(Palette.terrakotta)
                Text(jetzt.formatted(.dateTime.day().locale(Self.de)))
                    .font(.system(size: 60, weight: .light))
                    .monospacedDigit()
                Text(jetzt.formatted(.dateTime.month(.wide).year().locale(Self.de)))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 14)
                countdown
            }
        }
    }

    @ViewBuilder private var countdown: some View {
        if let f = Schuljahr.ferien(am: heute) {
            Text(f.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.salbei)
            Text("bis \(Tag.relativ(f.bis))").font(.subheadline).foregroundStyle(.secondary)
        } else if let f = Schuljahr.naechsteFerien(ab: heute) {
            let n = Schuljahr.schultage(bis: f.von, ab: heute)
            Text("\(n) Schultag\(n == 1 ? "" : "e")").font(.subheadline.weight(.semibold))
            Text(f.name == "Buß- und Bettag" ? "bis zum Buß- und Bettag" : "bis zu den \(f.name)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func datumUndCountdown(_ g: KachelGroesse) -> some View {
        Text(jetzt.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(Locale(identifier: "de_DE"))))
            .font(g == .gross ? .largeTitle.bold() : .title2.bold())
        if let f = Schuljahr.ferien(am: heute) {
            Label("\(f.name) bis \(Tag.relativ(f.bis))", systemImage: "sun.max.fill").foregroundStyle(Palette.salbei)
        } else if let f = Schuljahr.naechsteFerien(ab: heute) {
            let n = Schuljahr.schultage(bis: f.von, ab: heute)
            Label("Noch \(n) Schultag\(n == 1 ? "" : "e") bis \(f.name == "Buß- und Bettag" ? "zum Buß- und Bettag" : "zu den \(f.name)")",
                  systemImage: "hourglass")
                .foregroundStyle(.secondary)
            if g.istHoch, let danach = Schuljahr.naechsteFerien(ab: Tag.plus(f.bis, 1)) {
                Label("Danach: \(danach.name) ab \(danach.von.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "de_DE"))))",
                      systemImage: "calendar").font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    /// Laufende bzw. nächste Stunde; in größeren Kacheln auch die folgenden Stunden.
    @ViewBuilder private func naechsteStunden(_ g: KachelGroesse) -> some View {
        if let n = jetztOderNaechste {
            let s = n.stunde
            if !g.istBreit { Divider().padding(.vertical, 4) }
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
            let danach = store.unterricht(am: n.tag).filter { !$0.ausgefallen && $0.stunde > s.stunde }.sorted { $0.stunde < $1.stunde }
            if g != .klein && !danach.isEmpty {
                Text("DANACH").font(.caption.bold()).foregroundStyle(.secondary).padding(.top, 4)
                ForEach(danach.prefix(g.istHoch ? 8 : 2)) { d in
                    HStack(spacing: 8) {
                        Text("\(d.stunde + 1).").font(.callout.monospacedDigit()).foregroundStyle(.secondary).frame(width: 22, alignment: .leading)
                        RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(d.fach)).frame(width: 3, height: 18)
                        Text("\(store.klassenNamen(d.alleKlassen)) · \(d.fachText)").font(.callout).lineLimit(1)
                    }
                }
            }
        } else if Schuljahr.istSchultag(heute) {
            if !g.istBreit { Divider().padding(.vertical, 4) }
            Label("Für heute ist der Unterricht vorbei.", systemImage: "checkmark.circle").foregroundStyle(.secondary)
        }
    }

    /// Fokus-Design: große Karte „Jetzt“ – laufende bzw. nächste Stunde mit den Handgriffen, die man dafür braucht.
    @ViewBuilder private var jetztKarte: some View {
        let weiss = Color.white
        if feierabend {
            feierabendKarte
        } else if let n = jetztOderNaechste {
            let s = n.stunde
            let z = Schuljahr.stunden[s.stunde]
            let danach = store.unterricht(am: n.tag).filter { !$0.ausgefallen && $0.stunde > s.stunde }.sorted { $0.stunde < $1.stunde }
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(n.titel).font(.footnote.weight(.semibold)).tracking(0.4).foregroundStyle(weiss.opacity(0.75))
                    Text("\(store.klassenNamen(s.alleKlassen)) · \(s.fachText)")
                        .font(Stil.aktuell == .candlelight ? Stil.aktuell.titel(40) : .system(size: 40, weight: .bold)).foregroundStyle(weiss)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text("\(s.stunde + 1). Stunde · \(Schuljahr.zeit(z.beginn))–\(Schuljahr.zeit(z.ende))\(s.raum.isEmpty ? "" : " · " + s.raum)\(s.thema.isEmpty ? "" : " · " + s.thema)")
                        .font(.title3).foregroundStyle(weiss.opacity(0.85))
                    // Im Hochformat umbrechen, statt die Beschriftungen abzuschneiden.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { tagKnopf; neueHAKnopf(s, am: n.tag); tafelKnopf }
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) { tagKnopf; tafelKnopf }
                            neueHAKnopf(s, am: n.tag)
                        }
                        VStack(alignment: .leading, spacing: 10) { tagKnopf; neueHAKnopf(s, am: n.tag); tafelKnopf }
                    }
                    .padding(.top, 14)
                }
                Spacer(minLength: 0)
                if !danach.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("DANACH").font(.footnote.weight(.semibold)).tracking(0.4).foregroundStyle(weiss.opacity(0.75))
                        ForEach(danach.prefix(4)) { d in
                            let dz = Schuljahr.stunden[d.stunde]
                            HStack(spacing: 10) {
                                Text(Schuljahr.zeit(dz.beginn)).font(.callout.monospacedDigit()).foregroundStyle(weiss.opacity(0.7))
                                    .lineLimit(1).fixedSize()
                                    .frame(minWidth: 48, alignment: .leading)
                                Text("\(store.klassenNamen(d.alleKlassen)) · \(d.fachText)").font(.callout.weight(.medium))
                                    .foregroundStyle(weiss).lineLimit(1).minimumScaleFactor(0.75)
                            }
                        }
                    }
                    .frame(width: Stil.aktuell == .retro ? 330 : 280, alignment: .leading)
                    .padding(.leading, 24)
                    .overlay(alignment: .leading) { Rectangle().fill(weiss.opacity(0.25)).frame(width: 1) }
                }
            }
            .jetztKartenRahmen()
        } else {
            // Kein Unterricht eingetragen: Kachel trotzdem zeigen, mit den Handgriffen.
            VStack(alignment: .leading, spacing: 6) {
                Text("JETZT").font(.footnote.weight(.semibold)).tracking(0.4).foregroundStyle(weiss.opacity(0.75))
                Text("Kein Unterricht eingetragen")
                    .font(Stil.aktuell == .candlelight ? Stil.aktuell.titel(40) : .system(size: 40, weight: .bold)).foregroundStyle(weiss)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text("Im Ort Unterricht legst du den Stundenplan fest.").font(.title3).foregroundStyle(weiss.opacity(0.85))
                HStack(spacing: 10) {
                    jetztAktion("Stundenplan", "calendar", .unterricht)
                    tagKnopf
                    jetztAktion("Tafel", "rectangle.inset.filled.and.person.filled", .tafel)
                }
                .padding(.top, 14)
            }
            .jetztKartenRahmen()
        }
    }

    private var tagKnopf: some View { jetztAktion("Tag starten", "play.fill", .tag) }

    /// Unterricht für heute vorbei: Die Karte lädt zum Tagesabschluss ein.
    private var feierabend: Bool {
        guard !store.unterricht(am: heute).filter({ !$0.ausgefallen }).isEmpty else { return false }
        return store.laufendeStunde(jetzt) == nil && store.nochHeute(jetzt).isEmpty
    }

    private var feierabendKarte: some View {
        let weiss = Color.white, offen = store.offeneKontrollen(am: jetzt).count
        return VStack(alignment: .leading, spacing: 6) {
            Text("UNTERRICHT VORBEI").font(.footnote.weight(.semibold)).tracking(0.4).foregroundStyle(weiss.opacity(0.75))
            Text("Für heute erledigt?")
                .font(Stil.aktuell == .candlelight ? Stil.aktuell.titel(40) : .system(size: 40, weight: .bold)).foregroundStyle(weiss)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(offen == 0 ? "Keine Hausaufgabenkontrolle offen." : (offen == 1 ? "1 Hausaufgabenkontrolle ist noch offen." : "\(offen) Hausaufgabenkontrollen sind noch offen."))
                .font(.title3).foregroundStyle(weiss.opacity(0.85))
            HStack(spacing: 10) {
                jetztKnopf("Erledigt", "checkmark") { erledigtZeigen = true }
                jetztAktion("Dein Tag", "checklist", .tag)
            }
            .padding(.top, 14)
            if let n = jetztOderNaechste {
                Text("\(n.titel.capitalized): \(store.klassenNamen(n.stunde.alleKlassen)) · \(n.stunde.fachText), \(Schuljahr.zeit(Schuljahr.stunden[n.stunde.stunde].beginn)) Uhr")
                    .font(.callout).foregroundStyle(weiss.opacity(0.75)).padding(.top, 8)
            }
        }
        .jetztKartenRahmen()
    }
    private var tafelKnopf: some View { jetztAktion("Tafel", "rectangle.inset.filled.and.person.filled", .tafel) }
    private func neueHAKnopf(_ s: Unterricht, am tag: Date) -> some View {
        jetztKnopf("Neue Hausaufgabe", "plus.circle") { neueHausaufgabe(s, am: tag) }
    }

    private func jetztAktion(_ titel: String, _ symbol: String, _ modul: RootView.Item) -> some View {
        jetztKnopf(titel, symbol) { modulOeffnen(modul) }
    }

    /// Hausaufgabe zur Stunde im Banner: Klasse, Fach und Abgabe (nächste Stunde des Fachs) sind schon ausgefüllt.
    private func neueHausaufgabe(_ s: Unterricht, am tag: Date) {
        neueHA = Hausaufgabe(klasse: s.klasse, fach: s.fach, text: "", gestellt: tag,
                             faellig: store.naechsteStunde(klasse: s.klasse, fach: s.fach, nach: tag)
                                ?? Schuljahr.naechsterSchultag(nach: tag))
    }

    private func jetztKnopf(_ titel: String, _ symbol: String, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            Label(titel, systemImage: symbol).font(.callout.weight(.semibold))
                .lineLimit(1).fixedSize()
                .padding(.horizontal, 16).frame(height: 40)
                .background(Capsule().fill(Color.white.opacity(0.18)))
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }

    /// Laufende oder nächste Stunde (ohne ausgefallene). Ist heute nichts mehr, die erste Stunde des nächsten Schultags.
    private var jetztOderNaechste: (titel: String, stunde: Unterricht, tag: Date)? {
        let min = Tag.minutenSeitMitternacht(jetzt)
        let stunden = store.unterricht(am: heute).filter { !$0.ausgefallen }
        if let s = stunden.first(where: { let z = Schuljahr.stunden[$0.stunde]; return z.beginn <= min && min < z.ende }) {
            return ("JETZT · " + Self.rest(bis: Schuljahr.stunden[s.stunde].ende, min: min).uppercased(), s, heute)
        }
        if let s = stunden.filter({ Schuljahr.stunden[$0.stunde].beginn > min }).min(by: { $0.stunde < $1.stunde }) {
            return ("ALS NÄCHSTES", s, heute)
        }
        // Bis zu drei Wochen vorausschauen (Wochenende, Ferien).
        var tag = heute
        for _ in 0..<21 {
            tag = Schuljahr.naechsterSchultag(nach: tag)
            if let s = store.unterricht(am: tag).filter({ !$0.ausgefallen }).min(by: { $0.stunde < $1.stunde }) {
                let wochentag = tag.formatted(.dateTime.weekday(.wide).locale(Self.de)).uppercased()
                let morgen = Tag.cal.isDate(tag, inSameDayAs: Tag.cal.date(byAdding: .day, value: 1, to: heute) ?? heute)
                return ((morgen ? "MORGEN" : "ALS NÄCHSTES · " + wochentag), s, tag)
            }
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
        var ende: Int {
            switch self {
            case .stunde(let u): return Schuljahr.stunden[u.stunde].ende
            case .aufsicht(let a): return Schuljahr.pausen.first { $0.beginn == a.pause }?.ende ?? a.pause + 15
            }
        }
    }

    private func stundenKarte(_ g: KachelGroesse) -> some View {
        let alle = (store.unterricht(am: heute).map(HeuteZeile.stunde) + store.aufsichten(am: heute).map(HeuteZeile.aufsicht))
            .sorted { $0.beginn < $1.beginn }
        let min = Tag.minutenSeitMitternacht(jetzt)
        // In jeder Größe der ganze Tag; Vorbeies ist blass.
        let zeilen = alle
        return Karte(titel: "Stunden heute", symbol: "clock", oeffnen: oeffner(.stunden)) {
            if alle.isEmpty {
                Text(Schuljahr.istSchultag(heute) ? "Im Stundenplan steht heute nichts." : "Heute ist kein Unterricht.")
                    .foregroundStyle(.secondary)
            }
            KachelRaster(minBreite: g.istBreit ? 260 : 10_000, abstand: 8) {
                ForEach(zeilen) { zeile in
                    switch zeile {
                    case .stunde(let s): stundenZeile(s, min: min, ausfuehrlich: g.istHoch)
                    case .aufsicht(let a): aufsichtsZeile(a, min: min)
                    }
                }
            }
        }
    }

    private func stundenZeile(_ s: Unterricht, min: Int, ausfuehrlich: Bool) -> some View {
        let z = Schuljahr.stunden[s.stunde]
        let laeuft = z.beginn <= min && min < z.ende
        return HStack(spacing: 10) {
            Text("\(s.stunde + 1).").font(.headline).frame(width: 26)
            RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(s.fach)).frame(width: 4, height: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text("\(store.klassenNamen(s.alleKlassen)) · \(s.fachText)").fontWeight(laeuft ? .semibold : .regular)
                    .strikethrough(s.ausgefallen)
                Text("\(Schuljahr.zeit(z.beginn))–\(Schuljahr.zeit(z.ende))\(s.raum.isEmpty ? "" : " · " + s.raum)\(s.ausgefallen ? " · fällt aus" : (s.thema.isEmpty ? "" : " · " + s.thema))")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(ausfuehrlich ? 2 : 1)
            }
            Spacer()
            if laeuft { Text(Self.rest(bis: z.ende, min: min)).font(.caption.bold().monospacedDigit()).padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Color.accentColor.opacity(0.15))) }
        }
        .opacity(min >= z.ende ? 0.5 : 1)
    }

    /// „noch 23 Min“ bis zum Ende der laufenden Stunde bzw. Aufsicht.
    static func rest(bis ende: Int, min: Int) -> String { "noch \(max(ende - min, 1)) Min" }

    private func aufsichtsZeile(_ a: Aufsicht, min: Int) -> some View {
        let pa = Schuljahr.pausen.first { $0.beginn == a.pause }
        let ende = pa?.ende ?? a.pause + 15
        let laeuft = a.pause <= min && min < ende
        return HStack(spacing: 10) {
            Image(systemName: "eye.fill").foregroundStyle(Palette.kupfer).frame(width: 26)
            RoundedRectangle(cornerRadius: 2).fill(Palette.kupfer).frame(width: 4, height: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text("Aufsicht · \(a.titel)").fontWeight(laeuft ? .semibold : .regular)
                Text("\(pa?.name ?? "Pause") \(Schuljahr.zeit(a.pause))–\(Schuljahr.zeit(ende))\(a.notiz.map { " · " + $0 } ?? "")")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if laeuft { Text(Self.rest(bis: ende, min: min)).font(.caption.bold().monospacedDigit()).padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Palette.kupfer.opacity(0.15))) }
        }
        .opacity(min >= ende ? 0.5 : 1)
    }

    private func probenKarte(_ g: KachelGroesse) -> some View {
        // Zeitraum wächst mit der Kachel: 1, 2 oder 4 Wochen.
        let wochen = g == .gross ? 4 : (g == .klein ? 1 : 2)
        let bis = Tag.plus(heute, wochen * 7 + 1)
        let p = store.probenZeilen(abo: abo, jahrgang: probenJahrgang == 0 ? nil : probenJahrgang).filter { $0.datum >= heute && $0.datum < bis }
        let titel = (wochen == 1 ? "Proben diese Woche" : "Proben in den nächsten \(wochen) Wochen") + (probenJahrgang == 0 ? "" : " · Jgst. \(probenJahrgang)")
        return Karte(titel: titel, symbol: "doc.text.magnifyingglass", oeffnen: oeffner(.proben)) {
            if p.isEmpty { Text("Keine Proben geplant.").foregroundStyle(.secondary) }
            ForEach(p.prefix(g.listenZeilen + (g.istBreit ? g.listenZeilen : 0))) { x in
                HStack {
                    Text(x.titel).fontWeight(.medium).lineLimit(1)
                    Text(x.klasse).foregroundStyle(.secondary)
                    Spacer()
                    Text(Tag.relativ(x.datum)).font(.callout).foregroundStyle(.secondary)
                }
            }
            WeitereHinweis(anzahl: p.count - g.listenZeilen - (g.istBreit ? g.listenZeilen : 0)) { modulOeffnen(.proben) }
        }
    }

    private func termineKarte(_ g: KachelGroesse) -> some View {
        let morgen = Schuljahr.naechsterSchultag(nach: heute)
        return Karte(titel: g.istHoch ? "Termine" : "Termine heute", symbol: "calendar", oeffnen: oeffner(.termine)) {
            if g.istHoch {
                Text("Heute").font(.subheadline.bold())
                termine(am: heute)
                Text(Tag.relativ(morgen).prefix(1).uppercased() + Tag.relativ(morgen).dropFirst()).font(.subheadline.bold()).padding(.top, 6)
                termine(am: morgen)
            } else {
                termine(am: heute)
            }
        }
    }

    @ViewBuilder private func termine(am tag: Date) -> some View {
        let eigene = store.doc.termine.aktiv.filter { $0.findetStatt(am: tag) }
        // Nur Kategorien, die im Kalender unter „Einstellungen“ eingeschaltet sind.
        let aktiv = Set(store.doc.einstellungen.aktiveAbos.filter { !$0.istProbe }.map(\.name))
        let sm = abo.ereignisse(am: tag).filter { !$0.istProbe && aktiv.contains($0.kategorie) }
        Group {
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
                    Image(systemName: "building.columns").font(.caption).foregroundStyle(Palette.kupfer).help("Schulmanager")
                }
            }
        }
    }

    private func todoKarte(_ g: KachelGroesse) -> some View {
        let offen = store.doc.aufgaben.aktiv.filter { !$0.erledigt || geradeErledigt.contains($0.id) }
        // Klein: Eingabefeld oben, damit es ohne Scrollen erreichbar ist; weitere To-dos scrollen.
        return Karte(titel: offen.isEmpty ? "To-dos" : "To-dos (\(offen.count))", symbol: "checkmark.square") {
            if g == .klein { neuesTodoFeld }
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
                            .foregroundStyle(KarteTyp.todo.farbe)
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
            if g != .klein { neuesTodoFeld }
        }
    }

    private var neuesTodoFeld: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle").font(.title3).foregroundStyle(.tertiary)
            TextField("Neues To-do", text: $neuesTodo)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
            .onSubmit {
                let t = neuesTodo.trimmingCharacters(in: .whitespaces)
                guard !t.isEmpty else { return }
                store.speichere(Aufgabe(text: t), in: \.aufgaben)
                neuesTodo = ""
            }
    }
}

/// Karte im Stil der Apple-Widgets. Die Höhe richtet sich nach dem Inhalt.
struct Karte<Inhalt: View>: View {
    var titel: String?
    var symbol: String?
    /// Antippen des Titels öffnet das zugehörige Modul.
    var oeffnen: (() -> Void)?
    @ViewBuilder var inhalt: Inhalt
    @Environment(\.kachelFarbe) private var farbe

    private var kopf: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol ?? "circle").font(.subheadline.weight(.semibold))
            Text(titel ?? "").font(.subheadline.weight(.semibold))
            Spacer()
        }
        .foregroundStyle(farbe)
        .contentShape(Rectangle())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if titel != nil {
                if let oeffnen {
                    Button(action: oeffnen) { kopf }
                        .buttonStyle(.plain)
                        .help("\(titel ?? "") öffnen")
                } else {
                    kopf
                }
            }
            inhalt
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: Stil.aktuell.kachelRadius, style: .continuous)
                .fill(Palette.kachel)
                .overlay {
                    // Zirkus: Kachel in ihrer Farbe getönt. Retro: schwarzer Rahmen wie früher am Bildschirm.
                    if Stil.aktuell == .zirkus {
                        RoundedRectangle(cornerRadius: Stil.aktuell.kachelRadius, style: .continuous).fill(farbe.opacity(0.13))
                    } else if Stil.aktuell == .candlelight {
                        // Zarter Roségold-Rand.
                        RoundedRectangle(cornerRadius: Stil.aktuell.kachelRadius, style: .continuous)
                            .strokeBorder(LinearGradient(colors: [Color(hex: 0xE8C3A8), Color(hex: 0xE8A3B5)],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2)
                    } else if Stil.aktuell == .retro {
                        RoundedRectangle(cornerRadius: Stil.aktuell.kachelRadius, style: .continuous).strokeBorder(Color.primary, lineWidth: 1.5)
                    }
                }
                .shadow(color: Stil.aktuell == .candlelight ? Color(hex: 0xC97B92).opacity(0.18) : .black.opacity([.fokus, .retro].contains(Stil.aktuell) ? 0 : 0.06),
                        radius: Stil.aktuell == .candlelight ? 12 : 3, y: Stil.aktuell == .candlelight ? 4 : 1)
        )
    }
}

/// „Heute“ zeigt seine eigene große Überschrift: Titelleiste ausblenden.
struct OhneTitelleiste: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        content.toolbar(.hidden, for: .navigationBar)
        #else
        if #available(macOS 15.0, *) {
            content
                .toolbar(removing: .title)
                .toolbarBackground(.hidden, for: .windowToolbar)
        } else {
            content.toolbarBackground(.hidden, for: .windowToolbar)
        }
        #endif
    }
}

/// Fläche, Rand und Verzierung der Jetzt-Karte je Design.
private struct JetztKartenRahmen: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Stil.aktuell.jetztKarteFlaeche ?? AnyShapeStyle(Color(hex: 0x1F5C57))))
            .overlay(alignment: .topTrailing) {
                if Stil.aktuell == .candlelight {
                    // Zarte Ranke mit Herzen und Blüten.
                    HStack(spacing: 10) {
                        Image(systemName: "camera.macro").font(.system(size: 22))
                        Image(systemName: "heart.fill").font(.system(size: 14))
                        Image(systemName: "sparkle").font(.system(size: 12))
                    }
                    .foregroundStyle(Color.white.opacity(0.55))
                    .padding(18)
                    .accessibilityHidden(true)
                }
            }
    }
}

private extension View {
    func jetztKartenRahmen() -> some View { modifier(JetztKartenRahmen()) }
}
