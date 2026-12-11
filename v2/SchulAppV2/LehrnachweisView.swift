import SwiftUI

/// Lehrnachweis für eine Klasse und ein Fach: alle Stunden laut Stundenplan mit Thema und Inhalt,
/// als Vorschau und als PDF (A4) zum Teilen, Drucken oder Ablegen im ByCS-Drive.
struct LehrnachweisView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("v2.lehrkraftName") private var lehrkraft = ""
    @State private var klasse: UUID?
    @State private var fach = ""
    @State private var von = Schuljahr.beginn
    @State private var bis = Tag.start(Date())
    @State private var pdf: URL?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    KlassePicker(klasse: $klasse)
                    FachPicker(klasse: klasse, fach: $fach)
                    DatePicker("Von", selection: $von, displayedComponents: .date)
                    DatePicker("Bis", selection: $bis, in: von..., displayedComponents: .date)
                    TextField("Lehrkraft (für die Kopfzeile, optional)", text: $lehrkraft)
                }
                if let klasse, !fach.isEmpty {
                    let d = LehrnachweisDaten(store: store, klasse: klasse, fach: fach, von: von, bis: bis, lehrkraft: lehrkraft)
                    Section {
                        LabeledContent("Gehaltene Stunden", value: "\(d.stunden.filter { !$0.ausgefallen }.count)")
                        LabeledContent("Ausgefallen", value: "\(d.stunden.filter(\.ausgefallen).count)")
                        LabeledContent("Ohne Thema", value: "\(d.stunden.filter { !$0.ausgefallen && $0.thema.isEmpty }.count)")
                        if let pdf {
                            ShareLink(item: pdf) { Label("PDF teilen oder sichern", systemImage: "square.and.arrow.up") }
                        } else {
                            Button { pdf = d.pdf() } label: { Label("Lehrnachweis als PDF erstellen", systemImage: "doc.richtext") }
                                .disabled(d.stunden.isEmpty)
                        }
                    } footer: {
                        Text("Der Nachweis enthält alle Stunden dieser Klasse in diesem Fach laut Stundenplan, mit dem Thema und Inhalt, die du in der Stunde eingetragen hast.")
                    }
                    Section("Vorschau") {
                        if d.stunden.isEmpty { Text("Keine Stunden im Zeitraum.").foregroundStyle(.secondary) }
                        ForEach(d.stunden) { u in
                            HStack(alignment: .top) {
                                Text("\(u.datum.formatted(.dateTime.day().month(.twoDigits).year(.twoDigits))), \(u.stunde + 1).")
                                    .font(.callout.monospacedDigit()).frame(width: 110, alignment: .leading)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(u.ausgefallen ? "Ausfall" : (u.thema.isEmpty ? "–" : u.thema))
                                        .foregroundStyle(u.ausgefallen ? .orange : .primary)
                                    if !u.inhalt.isEmpty { Text(u.inhalt).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
                                }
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
            .onChange(of: von) { _, _ in pdf = nil }
            .onChange(of: bis) { _, _ in pdf = nil }
            .onChange(of: klasse) { _, _ in pdf = nil }
            .onChange(of: fach) { _, _ in pdf = nil }
            .onChange(of: store.doc) { _, _ in pdf = nil }
            .onAppear { if klasse == nil { klasse = store.klassen.first?.id } }
        }
        #if os(macOS)
        .frame(minWidth: 560, idealWidth: 620, minHeight: 600, idealHeight: 720)
        #endif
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

    /// Alle Stunden der Klasse in diesem Fach im Zeitraum (höchstens bis heute).
    var stunden: [Unterricht] {
        let idx = store.planungsIndex()
        var out: [Unterricht] = []
        var d = Tag.start(von)
        let ende = min(Tag.start(bis), Tag.start(Date()))
        while d <= ende {
            out += store.unterricht(am: d, index: idx).filter { $0.klasse == klasse && $0.fach == fach }
            d = Tag.plus(d, 1)
        }
        return out
    }

    // MARK: PDF

    enum Zeile: Hashable {
        case stunde(datum: String, std: String, thema: String, inhalt: String)
    }

    private var zeilen: [Zeile] {
        let df = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year()
        return stunden.map { u in
            .stunde(datum: u.datum.formatted(df), std: "\(u.stunde + 1).",
                    thema: u.ausgefallen ? "Ausfall" : (u.thema.isEmpty ? "–" : u.thema),
                    inhalt: u.ausgefallen ? "" : u.inhalt.replacingOccurrences(of: "\n", with: " "))
        }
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
            HStack(spacing: 6) {
                Text("Datum").frame(width: 62, alignment: .leading)
                Text("Std.").frame(width: 24, alignment: .leading)
                Text("Thema").frame(width: 170, alignment: .leading)
                Text("Inhalt").frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.system(size: 9, weight: .bold)).frame(height: 20)
            ForEach(Array(zeilen.enumerated()), id: \.offset) { _, z in
                switch z {
                case let .stunde(d, std, t, inh):
                    HStack(spacing: 6) {
                        Text(d).frame(width: 62, alignment: .leading)
                        Text(std).frame(width: 24, alignment: .leading)
                        Text(t).frame(width: 170, alignment: .leading).lineLimit(1)
                        Text(inh).frame(maxWidth: .infinity, alignment: .leading).lineLimit(1)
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
