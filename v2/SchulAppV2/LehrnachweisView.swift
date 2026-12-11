import SwiftUI

/// Lehrnachweis für eine Klasse und ein Fach: Stand der Stoffverteilung und alle gehaltenen Stunden,
/// als Vorschau und als PDF (A4) zum Teilen, Drucken oder Ablegen im ByCS-Drive.
struct LehrnachweisView: View {
    @EnvironmentObject private var store: SyncStore
    @AppStorage("v2.lehrkraftName") private var lehrkraft = ""
    let klasse: UUID
    let fach: String
    @State private var von = Schuljahr.beginn
    @State private var bis = Tag.start(Date())
    @State private var pdf: URL?

    private var daten: LehrnachweisDaten {
        LehrnachweisDaten(store: store, klasse: klasse, fach: fach, von: von, bis: bis, lehrkraft: lehrkraft)
    }

    var body: some View {
        let d = daten
        Form {
            Section {
                DatePicker("Von", selection: $von, displayedComponents: .date)
                DatePicker("Bis", selection: $bis, in: von..., displayedComponents: .date)
                TextField("Lehrkraft (für die Kopfzeile, optional)", text: $lehrkraft)
            }
            Section {
                LabeledContent("Gehaltene Stunden", value: "\(d.stunden.filter { !$0.ausgefallen }.count)")
                LabeledContent("Ausgefallen", value: "\(d.stunden.filter(\.ausgefallen).count)")
                LabeledContent("Lernbereiche erledigt", value: "\(d.bereiche.filter { $0.erledigtAm != nil }.count) von \(d.bereiche.count)")
                if let pdf {
                    ShareLink(item: pdf) { Label("PDF teilen oder sichern", systemImage: "square.and.arrow.up") }
                } else {
                    Button { pdf = d.pdf() } label: { Label("Lehrnachweis als PDF erstellen", systemImage: "doc.richtext") }
                        .disabled(d.stunden.isEmpty && d.bereiche.isEmpty)
                }
            } footer: {
                Text("Im Nachweis stehen nur Stunden, die du in der Planung als „gehalten“ oder „ausgefallen“ markiert hast.")
            }
            Section("Vorschau") {
                ForEach(d.stunden) { p in
                    HStack(alignment: .top) {
                        Text("\(p.datum.formatted(.dateTime.day().month(.twoDigits).year(.twoDigits))), \(p.stunde + 1).")
                            .font(.callout.monospacedDigit()).frame(width: 110, alignment: .leading)
                        Text(p.ausgefallen ? "Ausfall" : (p.thema.isEmpty ? "–" : p.thema))
                            .foregroundStyle(p.ausgefallen ? .orange : .primary)
                        Spacer()
                        if let lb = d.lernbereich(p) { Text("LB \(lb.nr)").font(.caption).foregroundStyle(.secondary) }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: von) { _, _ in pdf = nil }
        .onChange(of: bis) { _, _ in pdf = nil }
        .onChange(of: store.doc) { _, _ in pdf = nil }
    }
}

@MainActor
struct LehrnachweisDaten {
    let store: SyncStore
    let klasse: UUID
    let fach: String
    let von: Date
    let bis: Date
    let lehrkraft: String

    var bereiche: [Lernbereich] {
        store.doc.lernbereiche.aktiv.filter { $0.klasse == klasse && $0.fach == fach }.sorted { $0.nr < $1.nr }
    }

    var stunden: [StundenPlanung] {
        store.doc.planungen.aktiv
            .filter { $0.klasse == klasse && $0.fach == fach && ($0.gehalten || $0.ausgefallen) }
            .filter { $0.datum >= Tag.start(von) && $0.datum <= Tag.start(bis) }
            .sorted { ($0.datum, $0.stunde) < ($1.datum, $1.stunde) }
    }

    func lernbereich(_ p: StundenPlanung) -> Lernbereich? {
        p.lernbereich.flatMap { id in store.doc.lernbereiche.first { $0.id == id } }
    }

    // MARK: PDF

    enum Zeile: Hashable {
        case ueberschrift(String)
        case bereich(nr: Int, titel: String, kw: String, stunden: String, erledigt: String)
        case stunde(datum: String, std: String, thema: String, lb: String)
    }

    private var zeilen: [Zeile] {
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year()
        var z: [Zeile] = []
        if !bereiche.isEmpty {
            z.append(.ueberschrift("Stoffverteilung"))
            for lb in bereiche {
                let g = store.doc.planungen.aktiv.filter { $0.lernbereich == lb.id && $0.gehalten }.count
                let kw = lb.vonKW.map { v in lb.bisKW.map { $0 == v ? "KW \(v)" : "KW \(v)–\($0)" } ?? "ab KW \(v)" } ?? ""
                z.append(.bereich(nr: lb.nr, titel: lb.titel, kw: kw,
                                  stunden: lb.stunden.map { "\(g)/\($0)" } ?? "\(g)",
                                  erledigt: lb.erledigtAm.map { $0.formatted(df) } ?? "offen"))
            }
        }
        z.append(.ueberschrift("Gehaltene Stunden"))
        for p in stunden {
            z.append(.stunde(datum: p.datum.formatted(df), std: "\(p.stunde + 1).",
                             thema: p.ausgefallen ? "Ausfall" : (p.thema.isEmpty ? "–" : p.thema),
                             lb: lernbereich(p).map { "LB \($0.nr)" } ?? ""))
        }
        return z
    }

    func pdf() -> URL? {
        let proSeite = 34
        let alle = zeilen
        let seiten = stride(from: 0, to: max(alle.count, 1), by: proSeite).map { Array(alle[$0..<min($0 + proSeite, alle.count)]) }
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year()
        let titel = "Lehrnachweis \(store.klassenName(klasse)) \(fach)"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(titel) \(Tag.iso(von)) bis \(Tag.iso(bis)).pdf".replacingOccurrences(of: "/", with: "-"))
        var box = CGRect(x: 0, y: 0, width: 595, height: 842)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        for (i, inhalt) in seiten.enumerated() {
            let seite = LehrnachweisSeite(titel: titel,
                                          untertitel: "Zeitraum \(von.formatted(df)) – \(bis.formatted(df))" + (lehrkraft.isEmpty ? "" : " · Lehrkraft: \(lehrkraft)"),
                                          zeilen: inhalt, seite: i + 1, von: seiten.count, letzte: i == seiten.count - 1)
            let r = ImageRenderer(content: seite.frame(width: 595, height: 842))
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

/// Eine A4-Seite des Lehrnachweises (nur für das PDF).
struct LehrnachweisSeite: View {
    let titel: String
    let untertitel: String
    let zeilen: [LehrnachweisDaten.Zeile]
    let seite: Int
    let von: Int
    let letzte: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titel).font(.system(size: 16, weight: .bold))
                    Text(untertitel).font(.system(size: 9))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Johann-Peter-Wagner-Mittelschule Theres").font(.system(size: 9, weight: .semibold))
                    Text("Schuljahr 2026/27").font(.system(size: 9))
                }
            }
            .padding(.bottom, 10)
            Divider()
            ForEach(Array(zeilen.enumerated()), id: \.offset) { _, z in
                switch z {
                case .ueberschrift(let t):
                    Text(t).font(.system(size: 11, weight: .bold)).padding(.top, 10).padding(.bottom, 4)
                case let .bereich(nr, t, kw, st, erl):
                    HStack(spacing: 6) {
                        Text("LB \(nr)").frame(width: 34, alignment: .leading)
                        Text(t).frame(maxWidth: .infinity, alignment: .leading).lineLimit(1)
                        Text(kw).frame(width: 70, alignment: .leading)
                        Text(st).frame(width: 40, alignment: .trailing)
                        Text(erl).frame(width: 64, alignment: .trailing)
                    }
                    .font(.system(size: 9)).frame(height: 17)
                case let .stunde(d, std, t, lb):
                    HStack(spacing: 6) {
                        Text(d).frame(width: 62, alignment: .leading)
                        Text(std).frame(width: 20, alignment: .leading)
                        Text(t).frame(maxWidth: .infinity, alignment: .leading).lineLimit(1)
                        Text(lb).frame(width: 40, alignment: .trailing)
                    }
                    .font(.system(size: 9)).frame(height: 17)
                    .overlay(alignment: .bottom) { Rectangle().fill(Color.gray.opacity(0.25)).frame(height: 0.5) }
                }
            }
            Spacer()
            if letzte {
                HStack {
                    VStack(alignment: .leading) { Rectangle().frame(width: 180, height: 0.7); Text("Datum, Unterschrift Lehrkraft").font(.system(size: 8)) }
                    Spacer()
                    VStack(alignment: .leading) { Rectangle().frame(width: 180, height: 0.7); Text("Kenntnisnahme Schulleitung").font(.system(size: 8)) }
                }
                .padding(.bottom, 12)
            }
            Text("Seite \(seite) von \(von) · erstellt mit SchulApp am \(Date().formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()))")
                .font(.system(size: 7)).foregroundStyle(.gray)
        }
        .padding(40)
        .foregroundStyle(.black)
        .background(.white)
        .environment(\.colorScheme, .light)
    }
}
