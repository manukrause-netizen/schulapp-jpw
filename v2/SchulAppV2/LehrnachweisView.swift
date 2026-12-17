import SwiftUI
import QuickLook

/// Lehrnachweis: alle Stunden aller Klassen und Fächer laut Stundenplan mit Thema und Inhalt
/// sowie die sonstigen Tätigkeiten (Elterngespräche, Vertretungen …) als PDF mit Deckblatt
/// (A4 quer) zum Teilen, Drucken oder Ablegen im ByCS-Drive.
struct LehrnachweisView: View {
    enum Umfang: String, CaseIterable, Identifiable {
        case schuljahr = "Ganzes Schuljahr", wochen = "Bestimmte Wochen", zeitraum = "Von – bis"
        var id: String { rawValue }
    }

    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("v2.lehrkraftName") private var lehrkraft = ""
    @State private var umfang: Umfang = .schuljahr
    @State private var von = Schuljahr.beginn
    @State private var bis = Tag.start(Date())
    @State private var gewaehlt: Set<Date> = [Tag.montag(Date())]
    @State private var pdf: URL?
    /// Nach dem Erstellen sofort in der Vorschau öffnen.
    @State private var vorschau: URL?

    /// Alle Schulwochen (Montage) vom Schuljahresbeginn bis heute.
    private var alleWochen: [Date] {
        var out: [Date] = []
        var mo = Tag.montag(Schuljahr.beginn)
        let ende = Tag.montag(Date())
        while mo <= ende {
            if (0..<5).contains(where: { Schuljahr.istSchultag(Tag.plus(mo, $0)) }) { out.append(mo) }
            mo = Tag.plus(mo, 7)
        }
        return out
    }

    private var daten: LehrnachweisDaten {
        switch umfang {
        case .schuljahr:
            return LehrnachweisDaten(store: store, von: Schuljahr.beginn, bis: Tag.start(Date()), lehrkraft: lehrkraft)
        case .zeitraum:
            return LehrnachweisDaten(store: store, von: von, bis: bis, lehrkraft: lehrkraft)
        case .wochen:
            let w = gewaehlt.sorted()
            let a = w.first ?? Tag.montag(Date()), e = Tag.plus(w.last ?? a, 4)
            return LehrnachweisDaten(store: store, von: max(a, Schuljahr.beginn), bis: e, lehrkraft: lehrkraft, nurWochen: gewaehlt)
        }
    }

    var body: some View {
        let d = daten
        let eintraege = d.eintraege
        NavigationStack {
            Form {
                Section {
                    Picker("Zeitraum", selection: $umfang) {
                        ForEach(Umfang.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    switch umfang {
                    case .schuljahr:
                        LabeledContent("Zeitraum", value: "\(Schuljahr.beginn.formatted(.dateTime.day().month().year())) bis heute")
                    case .zeitraum:
                        DatePicker("Von", selection: $von, displayedComponents: .date)
                        DatePicker("Bis", selection: $bis, in: von..., displayedComponents: .date)
                    case .wochen:
                        wochenWahl
                    }
                    TextField("Lehrkraft (für die Kopfzeile, optional)", text: $lehrkraft)
                } footer: {
                    if umfang == .wochen { Text("Woche antippen zum An- oder Abwählen. Ferienwochen fehlen in der Liste.") }
                }
                Section {
                    let stunden = eintraege.filter { !$0.istTaetigkeit }
                    if umfang == .wochen { LabeledContent("Wochen", value: "\(gewaehlt.count)") }
                    LabeledContent("Gehaltene Stunden", value: "\(stunden.filter { !$0.ausgefallen }.count)")
                    LabeledContent("Ausgefallen", value: "\(stunden.filter(\.ausgefallen).count)")
                    LabeledContent("Ohne Thema", value: "\(stunden.filter { !$0.ausgefallen && $0.thema.isEmpty }.count)")
                    LabeledContent("Sonstige Tätigkeiten", value: "\(eintraege.filter(\.istTaetigkeit).count)")
                    Button {
                        if pdf == nil { pdf = d.pdf(eintraege) }
                        vorschau = pdf
                    } label: { Label(pdf == nil ? "Lehrnachweis als PDF erstellen" : "PDF öffnen", systemImage: "doc.richtext") }
                        .disabled(eintraege.isEmpty)
                    if let pdf {
                        ShareLink(item: pdf) { Label("PDF teilen oder sichern", systemImage: "square.and.arrow.up") }
                    }
                } footer: {
                    Text("Das PDF beginnt mit einem Deckblatt (Zeitraum, Übersicht, Datum und Unterschrift). Danach folgt pro Woche eine Querseite im Stundenraster mit Thema und Inhalt jeder Stunde und den sonstigen Tätigkeiten.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Lehrnachweis")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .quickLookPreview($vorschau)
            .onChange(of: umfang) { _, _ in pdf = nil }
            .onChange(of: von) { _, _ in pdf = nil }
            .onChange(of: bis) { _, _ in pdf = nil }
            .onChange(of: gewaehlt) { _, _ in pdf = nil }
            .onChange(of: store.doc) { _, _ in pdf = nil }
        }
        #if os(macOS)
        .frame(minWidth: 560, idealWidth: 680, minHeight: 600, idealHeight: 760)
        #endif
    }

    /// Kalenderwochen als Kacheln, dazu Schnellwahl.
    @ViewBuilder private var wochenWahl: some View {
        let alle = alleWochen
        let jetzt = Tag.montag(Date())
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                schnell("Diese Woche") { gewaehlt = [jetzt] }
                schnell("Letzte 4 Wochen") { gewaehlt = Set(alle.suffix(4)) }
                schnell("Alle") { gewaehlt = Set(alle) }
                schnell("Keine") { gewaehlt = [] }
            }
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
            ForEach(alle, id: \.self) { mo in
                let an = gewaehlt.contains(mo)
                Button {
                    if an { gewaehlt.remove(mo) } else { gewaehlt.insert(mo) }
                } label: {
                    VStack(spacing: 2) {
                        Text("KW \(Tag.cal.component(.weekOfYear, from: mo))").font(.subheadline.bold())
                        Text("\(mo.formatted(.dateTime.day().month(.defaultDigits)))–\(Tag.plus(mo, 4).formatted(.dateTime.day().month(.defaultDigits)))")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(an ? Color.accentColor : .primary)
                    .background(an ? Color.accentColor.opacity(0.12) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(an ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: an ? 1.5 : 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(an ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }

    private func schnell(_ t: String, _ a: @escaping () -> Void) -> some View {
        Button(t, action: a).buttonStyle(.bordered).controlSize(.small)
    }
}

@MainActor
struct LehrnachweisDaten {
    let store: SyncStore
    let von: Date
    let bis: Date
    let lehrkraft: String
    /// Nur diese Wochen (Montage); nil = ganzer Zeitraum.
    var nurWochen: Set<Date>? = nil

    /// Eine Zeile des Nachweises: Unterrichtsstunde oder sonstige Tätigkeit.
    struct Eintrag: Identifiable, Hashable {
        let id: String
        let datum: Date
        let sortStunde: Int
        let std: String
        let klasse: String
        let fach: String
        let thema: String
        let inhalt: String
        let ausgefallen: Bool
        let istTaetigkeit: Bool
        var kopf: String { istTaetigkeit ? "Sonstige Tätigkeit · \(fach)" : "\(klasse) · \(fach)" }
        var titel: String { ausgefallen ? "Ausfall" : (thema.isEmpty ? "–" : thema) }
    }

    /// Alle Stunden und Tätigkeiten im Zeitraum (höchstens bis heute), nach Tag und Stunde sortiert.
    var eintraege: [Eintrag] {
        let idx = store.planungsIndex()
        var out: [Eintrag] = []
        var d = Tag.start(von)
        let ende = min(Tag.start(bis), Tag.start(Date()))
        while d <= ende {
            if let w = nurWochen, !w.contains(Tag.montag(d)) { d = Tag.plus(d, 1); continue }
            for u in store.unterricht(am: d, index: idx) {
                out.append(Eintrag(id: u.id, datum: u.datum, sortStunde: u.stunde * 2, std: "\(u.stunde + 1). Std.",
                                   klasse: store.klassenNamen(u.alleKlassen), fach: u.fachText, thema: u.thema,
                                   inhalt: u.ausgefallen ? "" : u.inhalt, ausgefallen: u.ausgefallen, istTaetigkeit: false))
            }
            for t in store.taetigkeiten(am: d) {
                out.append(Eintrag(id: t.id.uuidString, datum: Tag.start(d), sortStunde: t.stunde.map { $0 * 2 + 1 } ?? 99,
                                   std: t.stundenText ?? "", klasse: "", fach: t.art.rawValue,
                                   thema: t.text.isEmpty ? t.art.rawValue : t.text, inhalt: "", ausgefallen: false, istTaetigkeit: true))
            }
            d = Tag.plus(d, 1)
        }
        return out.sorted { ($0.datum, $0.sortStunde) < ($1.datum, $1.sortStunde) }
    }

    // MARK: PDF (A4 quer, eine Seite pro Woche im Stundenraster)

    static let breite: CGFloat = 842, hoehe: CGFloat = 595

    struct ZelleDaten {
        let kopf: String
        let thema: String
        let inhalt: String
        let ausgefallen: Bool
        let farbe: Color
    }

    struct WocheDaten {
        let tage: [Date]
        let ferien: [String?]
        let imZeitraum: [Bool]
        /// [Tag][Stunde]
        let zellen: [[ZelleDaten?]]
        /// [Tag] → Texte der sonstigen Tätigkeiten
        let taetigkeiten: [[String]]
    }

    /// Alle Wochen im Zeitraum, die mindestens einen Schultag haben.
    func wochen() -> [WocheDaten] {
        let idx = store.planungsIndex()
        let start = Tag.start(von), ende = Tag.start(bis)
        var out: [WocheDaten] = []
        var mo = Tag.montag(start)
        while mo <= ende {
            if let w = nurWochen, !w.contains(mo) { mo = Tag.plus(mo, 7); continue }
            let tage = (0..<5).map { Tag.plus(mo, $0) }
            let im = tage.map { $0 >= start && $0 <= ende }
            if zip(tage, im).contains(where: { $1 && Schuljahr.istSchultag($0) }) {
                let zellen: [[ZelleDaten?]] = tage.enumerated().map { i, t in
                    let u = im[i] ? store.unterricht(am: t, index: idx) : []
                    return (0..<Schuljahr.stunden.count).map { st in
                        u.first { $0.stunde == st }.map {
                            ZelleDaten(kopf: "\(store.klassenNamen($0.alleKlassen)) · \($0.fachText)", thema: $0.thema,
                                       inhalt: $0.inhalt, ausgefallen: $0.ausgefallen, farbe: FachFarbe.farbe($0.fach))
                        }
                    }
                }
                let taet: [[String]] = tage.enumerated().map { i, t in
                    guard im[i] else { return [] }
                    return store.taetigkeiten(am: t).map { x in
                        [x.stundenText, x.art.rawValue + (x.text.isEmpty ? "" : ": " + x.text)].compactMap { $0 }.joined(separator: " · ")
                    }
                }
                out.append(WocheDaten(tage: tage, ferien: tage.map { Schuljahr.ferien(am: $0)?.name }, imZeitraum: im,
                                      zellen: zellen, taetigkeiten: taet))
            }
            mo = Tag.plus(mo, 7)
        }
        return out
    }

    func pdf(_ eintraege: [Eintrag]) -> URL? {
        let seiten = wochen()
        guard !seiten.isEmpty else { return nil }
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Lehrnachweis \(Tag.iso(von)) bis \(Tag.iso(bis)).pdf")
        var box = CGRect(x: 0, y: 0, width: Self.breite, height: Self.hoehe)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        let stunden = eintraege.filter { !$0.istTaetigkeit }
        let deckblatt = LehrnachweisDeckblatt(
            zeitraum: "\(von.formatted(df)) – \(min(bis, Date()).formatted(df))", lehrkraft: lehrkraft,
            werte: [("Gehaltene Stunden", "\(stunden.filter { !$0.ausgefallen }.count)"),
                    ("Ausgefallene Stunden", "\(stunden.filter(\.ausgefallen).count)"),
                    ("Sonstige Tätigkeiten", "\(eintraege.filter(\.istTaetigkeit).count)"),
                    ("Wochen", "\(seiten.count)")])
        ImageRenderer(content: deckblatt.frame(width: Self.breite, height: Self.hoehe).mitCopyright()).render { _, zeichne in
            ctx.beginPDFPage(nil)
            zeichne(ctx)
            ctx.endPDFPage()
        }
        for (i, w) in seiten.enumerated() {
            let kw = Tag.cal.component(.weekOfYear, from: w.tage[0])
            let seite = LehrnachweisSeite(
                titel: "Lehrnachweis · KW \(kw)",
                untertitel: "\(w.tage[0].formatted(df)) – \(w.tage[4].formatted(df))" + (lehrkraft.isEmpty ? "" : " · Lehrkraft: \(lehrkraft)"),
                woche: w, seite: i + 1, von: seiten.count)
            let r = ImageRenderer(content: seite.frame(width: Self.breite, height: Self.hoehe).mitCopyright())
            r.render { _, zeichne in
                ctx.beginPDFPage(nil)
                zeichne(ctx)
                ctx.endPDFPage()
            }
        }
        ctx.closePDF()
        return url
    }
}

/// Eine Woche als A4-Querseite im Stundenraster (nur für das PDF).
struct LehrnachweisSeite: View {
    let titel: String
    let untertitel: String
    let woche: LehrnachweisDaten.WocheDaten
    let seite: Int
    let von: Int

    private let spalte0: CGFloat = 44
    private let pausenHoehe: CGFloat = 11
    private let taetHoehe: CGFloat = 52

    private var stundenHoehe: CGFloat {
        let pausen = (0..<Schuljahr.stunden.count).reduce(0) { $0 + Schuljahr.pausen(nachStunde: $1).count }
        let frei: CGFloat = 595 - 2 * 28 - 44 - 18 - 30 - 16 - taetHoehe - CGFloat(pausen) * (pausenHoehe + 2)
        return max(24, frei / CGFloat(max(Schuljahr.stunden.count, 1)) - 2)
    }

    var body: some View {
        let h = stundenHoehe
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titel).font(.system(size: 15, weight: .bold))
                    Text(untertitel).font(.system(size: 9))
                }
                Spacer()
                HStack(alignment: .bottom, spacing: 10) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Schulprofil.name).font(.system(size: 9, weight: .semibold))
                        Text("Schuljahr \(ZeugnisTermine.schuljahr)").font(.system(size: 9))
                    }
                    SchulLogoBild(hoehe: 38)
                }
            }
            .frame(height: 44)
            // Kopfzeile mit Tagen
            HStack(spacing: 2) {
                Text("").frame(width: spalte0)
                ForEach(0..<5, id: \.self) { i in
                    VStack(spacing: 0) {
                        Text("\(Tag.wochentage[i]), \(woche.tage[i].formatted(.dateTime.day(.twoDigits).month(.twoDigits)))")
                            .font(.system(size: 8.5, weight: .bold))
                        if let f = woche.ferien[i] { Text(f).font(.system(size: 7)).foregroundStyle(.gray) }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 18)
            ForEach(0..<Schuljahr.stunden.count, id: \.self) { st in
                HStack(spacing: 2) {
                    VStack(spacing: 0) {
                        Text("\(st + 1).").font(.system(size: 8.5, weight: .bold))
                        Text("\(Schuljahr.zeit(Schuljahr.stunden[st].beginn))–\(Schuljahr.zeit(Schuljahr.stunden[st].ende))")
                            .font(.system(size: 6))
                    }
                    .frame(width: spalte0)
                    ForEach(0..<5, id: \.self) { i in zelle(woche.zellen[i][st], aktiv: woche.imZeitraum[i] && woche.ferien[i] == nil) }
                }
                .frame(height: h)
                .padding(.bottom, 2)
                ForEach(Array(Schuljahr.pausen(nachStunde: st).enumerated()), id: \.offset) { _, pa in
                    HStack(spacing: 2) {
                        Text("").frame(width: spalte0)
                        Text("\(pa.name) \(Schuljahr.zeit(pa.beginn))–\(Schuljahr.zeit(pa.ende))")
                            .font(.system(size: 6.5)).foregroundStyle(.gray)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.gray.opacity(0.08))
                    }
                    .frame(height: pausenHoehe)
                    .padding(.bottom, 2)
                }
            }
            HStack(alignment: .top, spacing: 2) {
                Text("Sonstige Tätigkeiten").font(.system(size: 6.5, weight: .bold)).multilineTextAlignment(.center).frame(width: spalte0)
                ForEach(0..<5, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(woche.taetigkeiten[i].enumerated()), id: \.offset) { _, t in
                            Text(t).font(.system(size: 6.5)).lineLimit(2)
                        }
                    }
                    .padding(3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .overlay(Rectangle().stroke(Color.gray.opacity(0.4), lineWidth: 0.5))
                }
            }
            .frame(height: taetHoehe)
            Spacer(minLength: 4)
            HStack(alignment: .bottom) {
                Spacer()
                Text("Woche \(seite) von \(von) · erstellt mit Lehrerpult am \(Date().formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()))")
                    .font(.system(size: 6.5)).foregroundStyle(.gray)
                Spacer()
            }
            .frame(height: 26)
        }
        .padding(28)
        .foregroundStyle(.black)
        .background(.white)
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder private func zelle(_ z: LehrnachweisDaten.ZelleDaten?, aktiv: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if let z, aktiv {
                Text(z.kopf).font(.system(size: 6.5, weight: .semibold)).foregroundStyle(.gray).lineLimit(1)
                if z.ausgefallen {
                    Text("Ausfall").font(.system(size: 7.5, weight: .semibold))
                } else {
                    Text(z.thema.isEmpty ? "–" : z.thema).font(.system(size: 7.5, weight: .semibold)).lineLimit(2)
                    if !z.inhalt.isEmpty {
                        Text(z.inhalt.replacingOccurrences(of: "\n", with: " ")).font(.system(size: 6.5)).lineLimit(4)
                    }
                }
            }
        }
        .padding(.horizontal, 4).padding(.vertical, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(z != nil && aktiv ? z!.farbe.opacity(0.10) : (aktiv ? Color.clear : Color.gray.opacity(0.06)))
        .overlay(alignment: .leading) {
            if let z, aktiv { Rectangle().fill(z.farbe).frame(width: 2) }
        }
        .overlay(Rectangle().stroke(Color.gray.opacity(0.4), lineWidth: 0.5))
    }
}

/// Deckblatt des Lehrnachweises mit Übersicht, Datum und Unterschriften (nur für das PDF).
struct LehrnachweisDeckblatt: View {
    let zeitraum: String
    let lehrkraft: String
    let werte: [(String, String)]

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Schulprofil.name).font(.system(size: 12, weight: .semibold))
                    Text("Schuljahr \(ZeugnisTermine.schuljahr)").font(.system(size: 11))
                }
                Spacer()
                SchulLogoBild(hoehe: 70)
            }
            Spacer()
            VStack(spacing: 10) {
                Text("Lehrnachweis").font(.system(size: 34, weight: .bold))
                Text(zeitraum).font(.system(size: 16))
                if !lehrkraft.isEmpty { Text("Lehrkraft: \(lehrkraft)").font(.system(size: 14)) }
            }
            Spacer().frame(height: 36)
            Grid(alignment: .leading, horizontalSpacing: 40, verticalSpacing: 8) {
                ForEach(Array(werte.enumerated()), id: \.offset) { _, w in
                    GridRow {
                        Text(w.0).font(.system(size: 12))
                        Text(w.1).font(.system(size: 12, weight: .semibold)).gridColumnAlignment(.trailing)
                    }
                }
            }
            .padding(.horizontal, 30).padding(.vertical, 16)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.5), lineWidth: 0.6))
            Spacer()
            HStack(alignment: .bottom, spacing: 60) {
                unterschrift("Datum, Unterschrift Lehrkraft")
                unterschrift("Datum, Kenntnisnahme Schulleitung")
            }
            .padding(.bottom, 10)
        }
        .padding(48)
        .foregroundStyle(.black)
        .background(.white)
        .environment(\.colorScheme, .light)
    }

    private func unterschrift(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Rectangle().frame(width: 260, height: 0.7)
            Text(text).font(.system(size: 9))
        }
    }
}
