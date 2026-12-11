import SwiftUI
import QuickLook

/// Lehrnachweis: alle Stunden aller Klassen und Fächer laut Stundenplan mit Thema und Inhalt
/// sowie die sonstigen Tätigkeiten (Elterngespräche, Vertretungen …), als Vorschau und als PDF
/// (A4 quer) zum Teilen, Drucken oder Ablegen im ByCS-Drive.
struct LehrnachweisView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("v2.lehrkraftName") private var lehrkraft = ""
    @State private var von = Schuljahr.beginn
    @State private var bis = Tag.start(Date())
    @State private var pdf: URL?
    /// Nach dem Erstellen sofort in der Vorschau öffnen.
    @State private var vorschau: URL?

    var body: some View {
        let d = LehrnachweisDaten(store: store, von: von, bis: bis, lehrkraft: lehrkraft)
        let eintraege = d.eintraege
        NavigationStack {
            Form {
                Section {
                    DatePicker("Von", selection: $von, displayedComponents: .date)
                    DatePicker("Bis", selection: $bis, in: von..., displayedComponents: .date)
                    TextField("Lehrkraft (für die Kopfzeile, optional)", text: $lehrkraft)
                }
                Section {
                    let stunden = eintraege.filter { !$0.istTaetigkeit }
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
                    Text("Der Nachweis enthält alle deine Stunden laut Stundenplan (mit Thema und Inhalt) und alle sonstigen Tätigkeiten im Zeitraum.")
                }
                Section("Vorschau") {
                    if eintraege.isEmpty { Text("Keine Einträge im Zeitraum.").foregroundStyle(.secondary) }
                    ForEach(eintraege) { e in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(e.datum.formatted(.dateTime.day().month(.twoDigits).year(.twoDigits)))
                                Text(e.std).foregroundStyle(.secondary)
                            }
                            .font(.callout.monospacedDigit()).frame(width: 90, alignment: .leading)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(e.kopf).font(.caption).foregroundStyle(.secondary)
                                Text(e.titel).foregroundStyle(e.ausgefallen ? .orange : .primary)
                                if !e.inhalt.isEmpty { Text(e.inhalt).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Lehrnachweis")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .quickLookPreview($vorschau)
            .onChange(of: von) { _, _ in pdf = nil }
            .onChange(of: bis) { _, _ in pdf = nil }
            .onChange(of: store.doc) { _, _ in pdf = nil }
        }
        #if os(macOS)
        .frame(minWidth: 560, idealWidth: 640, minHeight: 600, idealHeight: 720)
        #endif
    }
}

@MainActor
struct LehrnachweisDaten {
    let store: SyncStore
    let von: Date
    let bis: Date
    let lehrkraft: String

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
            for u in store.unterricht(am: d, index: idx) {
                out.append(Eintrag(id: u.id, datum: u.datum, sortStunde: u.stunde * 2, std: "\(u.stunde + 1). Std.",
                                   klasse: store.klassenName(u.klasse), fach: u.fach, thema: u.thema,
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

    // MARK: PDF (A4 quer)

    static let breite: CGFloat = 842, hoehe: CGFloat = 595

    func pdf(_ alle: [Eintrag]) -> URL? {
        let proSeite = 24
        let seiten = stride(from: 0, to: max(alle.count, 1), by: proSeite).map { Array(alle[$0..<min($0 + proSeite, alle.count)]) }
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year()
        let titel = "Lehrnachweis"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(titel) \(Tag.iso(von)) bis \(Tag.iso(bis)).pdf")
        var box = CGRect(x: 0, y: 0, width: Self.breite, height: Self.hoehe)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        for (i, inhalt) in seiten.enumerated() {
            let seite = LehrnachweisSeite(titel: titel,
                                          untertitel: "Zeitraum \(von.formatted(df)) – \(bis.formatted(df))" + (lehrkraft.isEmpty ? "" : " · Lehrkraft: \(lehrkraft)"),
                                          zeilen: inhalt, seite: i + 1, von: seiten.count, letzte: i == seiten.count - 1)
            let r = ImageRenderer(content: seite.frame(width: Self.breite, height: Self.hoehe))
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

/// Eine A4-Seite (quer) des Lehrnachweises (nur für das PDF).
struct LehrnachweisSeite: View {
    let titel: String
    let untertitel: String
    let zeilen: [LehrnachweisDaten.Eintrag]
    let seite: Int
    let von: Int
    let letzte: Bool

    private func zeile(_ a: String, _ b: String, _ c: String, _ d: String, _ e: String, _ f: String) -> some View {
        HStack(spacing: 6) {
            Text(a).frame(width: 56, alignment: .leading)
            Text(b).frame(width: 58, alignment: .leading)
            Text(c).frame(width: 40, alignment: .leading)
            Text(d).frame(width: 120, alignment: .leading)
            Text(e).frame(width: 190, alignment: .leading)
            Text(f).frame(maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(1)
    }

    var body: some View {
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year(.twoDigits)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titel).font(.system(size: 16, weight: .bold))
                    Text(untertitel).font(.system(size: 9))
                }
                Spacer()
                HStack(alignment: .bottom, spacing: 10) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Johann-Peter-Wagner-Mittelschule Theres").font(.system(size: 9, weight: .semibold))
                        Text("Schuljahr 2026/27").font(.system(size: 9))
                    }
                    Image("SchulLogo").resizable().interpolation(.high).scaledToFit().frame(height: 44)
                }
            }
            .padding(.bottom, 8)
            Divider()
            zeile("Datum", "Stunde", "Klasse", "Fach / Art", "Thema", "Inhalt")
                .font(.system(size: 9, weight: .bold)).frame(height: 20)
            ForEach(zeilen) { e in
                zeile(e.datum.formatted(df), e.std, e.klasse, e.fach, e.titel, e.inhalt.replacingOccurrences(of: "\n", with: " "))
                    .font(.system(size: 9, weight: e.istTaetigkeit ? .medium : .regular))
                    .frame(height: 17)
                    .background(e.istTaetigkeit ? Color.gray.opacity(0.08) : .clear)
                    .overlay(alignment: .bottom) { Rectangle().fill(Color.gray.opacity(0.25)).frame(height: 0.5) }
            }
            Spacer()
            if letzte {
                HStack {
                    VStack(alignment: .leading) { Rectangle().frame(width: 180, height: 0.7); Text("Datum, Unterschrift Lehrkraft").font(.system(size: 8)) }
                    Spacer()
                    VStack(alignment: .leading) { Rectangle().frame(width: 180, height: 0.7); Text("Kenntnisnahme Schulleitung").font(.system(size: 8)) }
                }
                .padding(.bottom, 10)
            }
            Text("Seite \(seite) von \(von) · erstellt mit SchulApp am \(Date().formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()))")
                .font(.system(size: 7)).foregroundStyle(.gray)
        }
        .padding(36)
        .foregroundStyle(.black)
        .background(.white)
        .environment(\.colorScheme, .light)
    }
}
