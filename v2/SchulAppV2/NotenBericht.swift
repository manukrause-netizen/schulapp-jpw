import SwiftUI
import Charts

/// Notenbericht einzelner Schüler als PDF (A4 hoch): alle Fächer mit allen Noten,
/// Schnitt und Verlaufsdiagramm (Noten als Punkte, Schnitt-Verlauf als Linie).
@MainActor
enum NotenBericht {
    struct FachDaten: Identifiable {
        let fach: String
        let noten: [Note]
        let probe: Int
        var id: String { fach }
        var schnitt: Double? { NotenAbschnitt.schnitt(noten, probe: probe) }
        /// Schnitt nach jeder Note (für die Verlaufslinie).
        var verlauf: [(datum: Date, schnitt: Double)] {
            var out: [(datum: Date, schnitt: Double)] = []
            for i in noten.indices {
                if let s = NotenAbschnitt.schnitt(Array(noten[...i]), probe: probe) { out.append((datum: noten[i].datum, schnitt: s)) }
            }
            return out
        }
    }

    static func faecher(store: SyncStore, klasse: UUID, schueler: UUID) -> [FachDaten] {
        let geloescht = Set(store.doc.nachweise.filter(\.geloescht).map(\.id))
        let noten = store.doc.noten.aktiv.filter { $0.schueler == schueler && !geloescht.contains($0.nachweis ?? UUID()) }
            .sorted { $0.datum < $1.datum }
        let gruppen = Dictionary(grouping: noten, by: \.fach)
        return gruppen.keys.sorted { (Faecher.alle.firstIndex(of: $0) ?? 999, $0) < (Faecher.alle.firstIndex(of: $1) ?? 999, $1) }
            .map { FachDaten(fach: $0, noten: gruppen[$0] ?? [], probe: store.probenGewicht(klasse: klasse, fach: $0)) }
    }

    /// Ein PDF für einen oder mehrere Schüler (jeder beginnt auf einer neuen Seite).
    static func pdf(store: SyncStore, klasse: Klasse, schueler: [Schueler]) -> URL? {
        let breite: CGFloat = 595, hoehe: CGFloat = 842
        let name = schueler.count == 1 ? "\(schueler[0].nachname) \(schueler[0].vorname)" : klasse.name
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Notenbericht \(name).pdf".replacingOccurrences(of: "/", with: "-"))
        var box = CGRect(x: 0, y: 0, width: breite, height: hoehe)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        for s in schueler {
            let f = faecher(store: store, klasse: klasse.id, schueler: s.id)
            // Seite 1: Übersicht + 3 Fächer, danach 4 Fächer pro Seite.
            var seiten: [[FachDaten]] = [Array(f.prefix(3))]
            var rest = Array(f.dropFirst(3))
            while !rest.isEmpty { seiten.append(Array(rest.prefix(4))); rest = Array(rest.dropFirst(4)) }
            for (i, teil) in seiten.enumerated() {
                let seite = NotenBerichtSeite(klasse: klasse.name, schueler: s, alle: f, faecher: teil,
                                              ersteSeite: i == 0, seite: i + 1, von: seiten.count)
                let r = ImageRenderer(content: seite.frame(width: breite, height: hoehe))
                r.render { _, zeichne in
                    ctx.beginPDFPage(nil)
                    zeichne(ctx)
                    ctx.endPDFPage()
                }
            }
        }
        ctx.closePDF()
        return url
    }
}

struct NotenBerichtSeite: View {
    let klasse: String
    let schueler: Schueler
    let alle: [NotenBericht.FachDaten]
    let faecher: [NotenBericht.FachDaten]
    let ersteSeite: Bool
    let seite: Int
    let von: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notenbericht").font(.system(size: 16, weight: .bold))
                    Text("\(schueler.vorname) \(schueler.nachname) · Klasse \(klasse)").font(.system(size: 11, weight: .semibold))
                    Text("Stand \(Date().formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()))"
                         + (schueler.kuerzel.isEmpty ? "" : " · " + schueler.kuerzel.joined(separator: " · ")))
                        .font(.system(size: 9))
                }
                Spacer()
                HStack(alignment: .bottom, spacing: 8) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Johann-Peter-Wagner-Mittelschule Theres").font(.system(size: 8, weight: .semibold))
                        Text("Schuljahr 2026/27").font(.system(size: 8))
                    }
                    Image("SchulLogo").resizable().interpolation(.high).scaledToFit().frame(height: 36)
                }
            }
            if ersteSeite { uebersicht }
            if alle.isEmpty {
                Text("Noch keine Noten eingetragen.").font(.system(size: 10)).foregroundStyle(.gray)
            }
            ForEach(faecher) { FachBlock(d: $0) }
            Spacer(minLength: 0)
            HStack {
                Text("P = Probe · KP = Kurzprobe · M = Mündlich · S = Sonstiges · Linie = Schnitt-Verlauf, Punkte = einzelne Noten")
                Spacer()
                Text("Seite \(seite) von \(von)")
            }
            .font(.system(size: 7)).foregroundStyle(.gray)
        }
        .padding(28)
        .foregroundStyle(.black)
        .background(.white)
    }

    private var uebersicht: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Übersicht").font(.system(size: 11, weight: .bold))
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 2) {
                GridRow {
                    Text("Fach"); Text("Noten"); Text("Schnitt")
                }
                .font(.system(size: 8.5, weight: .bold))
                ForEach(alle) { d in
                    GridRow {
                        HStack(spacing: 4) {
                            Circle().fill(FachFarbe.farbe(d.fach)).frame(width: 6, height: 6)
                            Text(d.fach)
                        }
                        Text(d.noten.map { "\($0.note)" }.joined(separator: " "))
                        Text(NotenTabelle.zahl(d.schnitt)).fontWeight(.semibold)
                    }
                    .font(.system(size: 8.5))
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.4), lineWidth: 0.6))
    }
}

/// Ein Fach: Verlaufsdiagramm links, alle Noten rechts.
struct FachBlock: View {
    let d: NotenBericht.FachDaten

    var body: some View {
        let farbe = FachFarbe.farbe(d.fach)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Circle().fill(farbe).frame(width: 8, height: 8)
                Text(d.fach).font(.system(size: 11, weight: .bold))
                Spacer()
                Text("Schnitt " + NotenTabelle.zahl(d.schnitt)).font(.system(size: 10, weight: .semibold))
            }
            HStack(alignment: .top, spacing: 12) {
                Chart {
                    ForEach(Array(d.verlauf.enumerated()), id: \.offset) { _, p in
                        LineMark(x: .value("Datum", p.datum), y: .value("Schnitt", 7 - p.schnitt))
                            .foregroundStyle(farbe)
                            .interpolationMethod(.monotone)
                    }
                    ForEach(d.noten) { n in
                        PointMark(x: .value("Datum", n.datum), y: .value("Note", 7 - Double(n.note)))
                            .foregroundStyle(n.note >= 5 ? Color.red : Color.black)
                            .symbolSize(18)
                    }
                    RuleMark(y: .value("4,5", 7 - 4.5)).foregroundStyle(Color.red.opacity(0.3))
                        .lineStyle(StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                }
                .chartYScale(domain: 1.0...6.0)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]) { v in
                        AxisGridLine().foregroundStyle(Color.gray.opacity(0.25))
                        AxisValueLabel {
                            if let x = v.as(Double.self) { Text("\(Int(7 - x))").font(.system(size: 7)) }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { v in
                        AxisGridLine().foregroundStyle(Color.gray.opacity(0.15))
                        AxisValueLabel {
                            if let x = v.as(Date.self) { Text(NotenTabelle.datum(x)).font(.system(size: 7)) }
                        }
                    }
                }
                .frame(width: 250, height: 120)
                LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                          alignment: .leading, spacing: 2) {
                    ForEach(d.noten.prefix(24)) { n in
                        HStack(spacing: 4) {
                            Text("\(n.note)").font(.system(size: 8.5, weight: .bold)).foregroundStyle(n.note >= 5 ? Color.red : Color.black)
                            Text(NotenTabelle.datum(n.datum) + " " + n.art.kurz + "×" + NotenTabelle.faktorText(n.faktor(probe: d.probe))
                                 + (n.thema.isEmpty ? "" : " " + n.thema))
                                .font(.system(size: 7.5)).lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .padding(8)
        .frame(height: 158, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.4), lineWidth: 0.6))
    }
}
