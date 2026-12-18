import SwiftUI
import Charts

/// Öffnet sich beim Tippen auf einen Namen in der Notenverwaltung: alle Noten des Schülers,
/// Verlauf je Fach als Diagramm und Exporte. Aufbau wie die anderen Detailseiten:
/// Großtitel (Name) → Kennzahlen → ein Abschnitt je Fach → Export.
struct SchuelerNotenView: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let klasse: Klasse
    let schueler: Schueler
    /// Fach, das in der Notenverwaltung gerade offen ist (steht oben, „Einzelnote“ trägt dafür ein).
    let fach: String?

    @State private var einzel = false
    @State private var vorschau: URL?
    @State private var csv: CSVDatei?
    @State private var csvExport = false

    private var faecher: [NotenBericht.FachDaten] {
        let alle = NotenBericht.faecher(store: store, klasse: klasse.id, schueler: schueler.id)
        guard let fach, let i = alle.firstIndex(where: { $0.fach == fach }) else { return alle }
        var sortiert = alle
        sortiert.insert(sortiert.remove(at: i), at: 0)
        return sortiert
    }

    var body: some View {
        let f = faecher
        let schnitte = f.compactMap(\.schnitt)
        let gesamt = schnitte.isEmpty ? nil : schnitte.reduce(0, +) / Double(schnitte.count)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    kopf
                    kennzahlen(gesamt: gesamt, anzahl: f.reduce(0) { $0 + $1.noten.count }, faecher: f.count)
                    if f.isEmpty {
                        ContentUnavailableView("Noch keine Noten", systemImage: "chart.xyaxis.line",
                                               description: Text("Sobald \(schueler.vorname) Noten hat, erscheinen sie hier mit Verlauf."))
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Fächer").font(.title3.weight(.semibold))
                            ForEach(f) { d in FachKarte(d: d, hervorheben: d.fach == fach) }
                        }
                    }
                    export
                }
                .padding(20)
                .frame(maxWidth: 820, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(NotenGrund())
            .navigationTitle("Noten")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .sheet(isPresented: $einzel) {
                if let fach { EinzelnotenView(klasse: klasse.id, fach: fach, schueler: schueler) }
            }
            .pdfVorschau($vorschau)
            .fileExporter(isPresented: $csvExport, document: csv, contentType: .commaSeparatedText,
                          defaultFilename: "Noten \(schueler.nachname) \(schueler.vorname)") { _ in }
        }
        #if os(macOS)
        .frame(minWidth: 640, minHeight: 620)
        #else
        .grossesBlatt()
        #endif
    }

    // MARK: Ebene 1 – wer

    private var kopf: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(schueler.vorname) \(schueler.nachname)").font(.largeTitle.weight(.bold))
            HStack(spacing: 8) {
                Text("Klasse \(klasse.name)").foregroundStyle(.secondary)
                if !schueler.kuerzel.isEmpty {
                    Text(schueler.kuerzel.joined(separator: " ")).foregroundStyle(Palette.kupfer)
                        .help(Schueler.kuerzelLegende)
                }
            }
            .font(.subheadline)
        }
    }

    // MARK: Ebene 2 – Kennzahlen

    private func kennzahlen(gesamt: Double?, anzahl: Int, faecher: Int) -> some View {
        HStack(spacing: 12) {
            if let fach {
                let s = self.faecher.first { $0.fach == fach }?.schnitt
                kennzahl("Schnitt \(fach)", NotenTabelle.zahl(s), warnung: (s ?? 0) > 4.5)
            }
            kennzahl("Ø alle Fächer", NotenTabelle.zahl(gesamt), warnung: (gesamt ?? 0) > 4.5)
            kennzahl("Noten", "\(anzahl)", warnung: false)
            kennzahl("Fächer", "\(faecher)", warnung: false)
        }
    }

    private func kennzahl(_ titel: String, _ wert: String, warnung: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(wert).font(.title2.weight(.semibold).monospacedDigit())
                .foregroundStyle(warnung ? Palette.terrakotta : Color.primary)
            Text(titel).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.kachel))
    }

    // MARK: Ebene 4 – Aktionen

    private var export: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Export").font(.title3.weight(.semibold))
            VStack(spacing: 0) {
                aktion("Notenbericht als PDF", "chart.xyaxis.line") {
                    vorschau = NotenBericht.pdf(store: store, klasse: klasse, schueler: [schueler])
                }
                ListenTrenner(einzug: 52)
                aktion("Alle Noten als CSV (Excel)", "tablecells") {
                    csv = CSVDatei(text: csvText)
                    csvExport = true
                }
                if let fach {
                    ListenTrenner(einzug: 52)
                    aktion("Einzelnote in \(fach) eintragen", "plus.circle") { einzel = true }
                }
            }
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.kachel))
        }
    }

    private func aktion(_ titel: String, _ symbol: String, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            HStack(spacing: 14) {
                Image(systemName: symbol).frame(width: 24).foregroundStyle(Color.accentColor)
                Text(titel).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14).frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var csvText: String {
        func feld(_ s: String) -> String { s.contains(";") || s.contains("\"") ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s }
        var zeilen = ["Fach;Datum;Art;Note;Gewicht;Thema"]
        for d in faecher {
            for n in d.noten {
                zeilen.append([d.fach, n.datum.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()), n.art.rawValue,
                               "\(n.note)", NotenTabelle.faktorText(n.faktor(probe: d.probe)), n.thema].map(feld).joined(separator: ";"))
            }
            zeilen.append([d.fach, "", "Schnitt", NotenTabelle.zahl(d.schnitt), "", ""].map(feld).joined(separator: ";"))
        }
        return zeilen.joined(separator: "\n")
    }
}

/// Ein Fach: Schnitt, Verlauf (Linie = Schnitt nach jeder Note, Punkte = Einzelnoten) und Liste der Noten.
private struct FachKarte: View {
    let d: NotenBericht.FachDaten
    let hervorheben: Bool

    var body: some View {
        let farbe = FachFarbe.farbe(d.fach)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Circle().fill(farbe).frame(width: 10, height: 10)
                Text(d.fach).font(.headline)
                if hervorheben { Text("aktuelles Fach").font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Text("Ø " + NotenTabelle.zahl(d.schnitt)).font(.headline.monospacedDigit())
                    .foregroundStyle((d.schnitt ?? 0) > 4.5 ? Palette.terrakotta : Color.primary)
            }
            if d.noten.count > 1 {
                Chart {
                    ForEach(Array(d.verlauf.enumerated()), id: \.offset) { _, p in
                        LineMark(x: .value("Datum", p.datum), y: .value("Schnitt", 7 - p.schnitt))
                            .foregroundStyle(farbe).interpolationMethod(.monotone)
                    }
                    ForEach(d.noten) { n in
                        PointMark(x: .value("Datum", n.datum), y: .value("Note", 7 - Double(n.note)))
                            .foregroundStyle(n.note >= 5 ? Palette.terrakotta : Color.primary)
                            .symbolSize(36)
                    }
                    RuleMark(y: .value("4,5", 7 - 4.5)).foregroundStyle(Palette.terrakotta.opacity(0.35))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                .chartYScale(domain: 1.0...6.0)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]) { v in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.08))
                        AxisValueLabel { if let x = v.as(Double.self) { Text("\(Int(7 - x))") } }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { v in
                        AxisValueLabel { if let x = v.as(Date.self) { Text(NotenTabelle.datum(x)) } }
                    }
                }
                .frame(height: 150)
            }
            VStack(spacing: 0) {
                ForEach(Array(d.noten.reversed().enumerated()), id: \.element.id) { i, n in
                    if i > 0 { ListenTrenner(einzug: 0) }
                    HStack(spacing: 12) {
                        Text("\(n.note)").font(.headline.monospacedDigit()).frame(width: 22)
                            .foregroundStyle(n.note >= 5 ? Palette.terrakotta : Color.primary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(n.art.rawValue + (n.thema.isEmpty ? "" : " · " + n.thema)).lineLimit(1)
                            Text(NotenTabelle.datum(n.datum) + " · zählt " + NotenTabelle.faktorText(n.faktor(probe: d.probe)) + "-fach")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 8)
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.kachel))
    }
}
