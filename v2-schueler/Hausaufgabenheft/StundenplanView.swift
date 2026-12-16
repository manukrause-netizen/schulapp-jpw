import SwiftUI

// Klassenstundenplan: kommt von einer Lehrkraft (Lehrerpult → Unterricht → Klassenstundenplan) in der Klassendatei.
// Liegen mehrere Pläne vor (z. B. Klassenleitung und Fachlehrkraft), gilt der zuletzt geänderte.

struct PlanZeile: Identifiable, Equatable {
    var id: String { "\(tag)-\(stunde)" }
    let tag: Int
    let stunde: Int
    let faecher: [String]
    let lehrkraft: String
    let raum: String
    let beginn: Int?
    let ende: Int?

    var fach: String { faecher.first ?? "" }
    var fachText: String { faecher.count > 1 ? faecher.map(Faecher.kurz).joined(separator: " / ") : fach }
    var zusatz: String { [lehrkraft, raum].filter { !$0.isEmpty }.joined(separator: " · ") }
}

extension Heft {
    /// Neuester Stundenplan der eigenen Klasse und wer ihn geschickt hat.
    var stundenplan: (plan: Klassenfeed.Stundenplan, lehrkraft: String?)? {
        let feeds = daten.feeds.values.filter { daten.klasse == nil || $0.klasse == daten.klasse }
        return feeds.compactMap { f in f.stundenplan.map { (plan: $0, lehrkraft: f.lehrkraft) } }
            .max { ($0.plan.standDatum ?? .distantPast) < ($1.plan.standDatum ?? .distantPast) }
    }

    /// Stunden eines Wochentags (Mo = 1 … Fr = 5), nach Stunde sortiert.
    func stunden(tag: Int) -> [PlanZeile] {
        guard let p = stundenplan?.plan else { return [] }
        return p.stunden.filter { $0.tag == tag }
            .sorted { $0.stunde < $1.stunde }
            .map { s in
                let z = s.stunde < p.zeiten.count ? p.zeiten[s.stunde] : nil
                return PlanZeile(tag: s.tag, stunde: s.stunde, faecher: s.alleFaecher, lehrkraft: s.lehrkraft ?? "",
                                 raum: s.raum ?? "", beginn: z?.beginn, ende: z?.ende)
            }
    }

    /// Tag, den die Übersicht zeigt: heute bis zum Ende der letzten Stunde, danach der nächste Schultag.
    var stundenplanTag: Date {
        let heute = Tag.start(Date())
        if Schuljahr.istSchultag(heute) {
            let ende = stunden(tag: Tag.wochentag(heute)).compactMap(\.ende).max() ?? 0
            if Planzeit.jetzt < ende { return heute }
        }
        return Schuljahr.naechsterSchultag(nach: heute)
    }
}

enum Planzeit {
    /// Minuten seit Mitternacht.
    static var jetzt: Int {
        let c = Tag.cal.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
    static func text(_ min: Int) -> String { String(format: "%d:%02d", min / 60, min % 60) }
    static let wochentage = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag"]
    static let kurz = ["Mo", "Di", "Mi", "Do", "Fr"]
}

// MARK: - Kachel der Übersicht

struct StundenplanKachel: View {
    @EnvironmentObject private var heft: Heft

    var body: some View {
        let tag = heft.stundenplanTag
        let heute = Tag.gleich(tag, Date())
        let zeilen = heft.stunden(tag: Tag.wochentag(tag))
        let jetzt = Planzeit.jetzt
        Kachel(titel: "Stundenplan", symbol: "calendar", farbe: Palette.himmel, ziel: .stundenplan) {
            Text(heute ? "Heute" : Tag.relativ(tag) == "morgen" ? "Morgen" : Tag.lang(tag))
                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            if zeilen.isEmpty {
                Text("Kein Unterricht eingetragen").foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(zeilen) { z in
                        let laeuft = heute && (z.beginn ?? .max) <= jetzt && jetzt < (z.ende ?? 0)
                        let vorbei = heute && (z.ende ?? .max) <= jetzt
                        HStack(spacing: 8) {
                            Text("\(z.stunde + 1).")
                                .font(.callout.monospacedDigit().weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 26, alignment: .trailing)
                            FachMarke(fach: z.fach)
                            Text(z.fachText).lineLimit(1)
                            Spacer(minLength: 4)
                            if !z.raum.isEmpty {
                                Text(z.raum).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        .padding(.vertical, 4)
                        .padding(.horizontal, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(laeuft ? Palette.himmel.opacity(0.15) : .clear))
                        .opacity(vorbei ? 0.45 : 1)
                    }
                }
            }
        }
    }
}

// MARK: - Ganze Woche

struct StundenplanView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.abrufen) private var abrufen
    @Environment(\.horizontalSizeClass) private var breite
    @State private var tag = 1

    private var heute: Date { Tag.start(Date()) }
    /// Wochentag von heute, wenn Schultag (für die Hervorhebung), sonst nil.
    private var heuteTag: Int? {
        let w = Tag.wochentag(heute)
        return w <= 5 && Schuljahr.istSchultag(heute) ? w : nil
    }

    var body: some View {
        Group {
            if let sp = heft.stundenplan {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let f = Schuljahr.ferien(am: heute), f.von != f.bis {
                            Label("Gerade sind \(f.name). Der Plan gilt wieder ab \(Tag.lang(Schuljahr.naechsterSchultag(nach: f.bis))).",
                                  systemImage: "sun.max.fill")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        if breite == .regular { woche(sp.plan) } else { einTag(sp.plan) }
                        fuss(sp)
                    }
                    .padding(.horizontal, breite == .regular ? 24 : 16)
                    .padding(.vertical, 12)
                }
                .background(Color(.systemGroupedBackground))
            } else {
                ContentUnavailableView("Noch kein Stundenplan", systemImage: "calendar",
                                       description: Text("Sobald eine Lehrkraft den Stundenplan deiner Klasse schickt, erscheint er hier."))
            }
        }
        .refreshable { await abrufen() }
        .navigationTitle("Stundenplan")
        .onAppear { tag = Tag.wochentag(heft.stundenplanTag) }
    }

    private func fuss(_ sp: (plan: Klassenfeed.Stundenplan, lehrkraft: String?)) -> some View {
        let teile = [sp.lehrkraft.map { "von \($0)" },
                     sp.plan.standDatum.map { "Stand \($0.formatted(.dateTime.day().month(.twoDigits).year().locale(Locale(identifier: "de_DE"))))" }]
            .compactMap { $0 }
        return Text(teile.joined(separator: " · "))
            .font(.footnote).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    /// Anzahl der Zeilen: bis zur letzten belegten Stunde.
    private func stundenAnzahl(_ p: Klassenfeed.Stundenplan) -> Int {
        max((p.stunden.map(\.stunde).max() ?? -1) + 1, 0)
    }

    private func pausen(_ p: Klassenfeed.Stundenplan, nach st: Int) -> [Klassenfeed.Stundenplan.Zeit] {
        guard st < p.zeiten.count else { return [] }
        let nach = p.zeiten[st].ende
        let vor = st + 1 < p.zeiten.count ? p.zeiten[st + 1].beginn : 24 * 60
        return (p.pausen ?? []).filter { $0.beginn >= nach && $0.beginn < vor }
    }

    // MARK: iPad: Raster Mo–Fr

    private func woche(_ p: Klassenfeed.Stundenplan) -> some View {
        let n = stundenAnzahl(p)
        let jetzt = Planzeit.jetzt
        return Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                Color.clear.frame(width: 56, height: 1)
                ForEach(1...5, id: \.self) { t in
                    Text(Planzeit.wochentage[t - 1])
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(t == heuteTag ? Palette.himmel : .primary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(0..<n, id: \.self) { st in
                GridRow {
                    VStack(spacing: 0) {
                        Text("\(st + 1).").font(.headline)
                        if st < p.zeiten.count {
                            Text(Planzeit.text(p.zeiten[st].beginn)).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 56)
                    ForEach(1...5, id: \.self) { t in
                        let z = heft.stunden(tag: t).first { $0.stunde == st }
                        let laeuft = t == heuteTag && (z?.beginn ?? .max) <= jetzt && jetzt < (z?.ende ?? 0)
                        zelle(z, hervor: laeuft, heute: t == heuteTag)
                    }
                }
                ForEach(Array(pausen(p, nach: st).enumerated()), id: \.offset) { _, pa in
                    GridRow {
                        Text(pa.name ?? "Pause").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                            .lineLimit(1).minimumScaleFactor(0.7).frame(width: 56)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.secondary.opacity(0.06))
                            .frame(height: 18)
                            .gridCellColumns(5)
                    }
                }
            }
        }
    }

    @ViewBuilder private func zelle(_ z: PlanZeile?, hervor: Bool, heute: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let z {
                Text(z.fachText).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                if !z.zusatz.isEmpty {
                    Text(z.zusatz).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .padding(.horizontal, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(z.map { Faecher.farbe($0.fach).opacity(0.16) } ?? Color(.secondarySystemGroupedBackground).opacity(heute ? 1 : 0.6)))
        .overlay(alignment: .leading) {
            if let z { RoundedRectangle(cornerRadius: 2).fill(Faecher.farbe(z.fach)).frame(width: 4).padding(.vertical, 8) }
        }
        .overlay {
            if hervor {
                RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.himmel, lineWidth: 2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: iPhone: ein Tag

    private func einTag(_ p: Klassenfeed.Stundenplan) -> some View {
        let zeilen = heft.stunden(tag: tag)
        let jetzt = Planzeit.jetzt
        return VStack(alignment: .leading, spacing: 12) {
            Picker("Tag", selection: $tag) {
                ForEach(1...5, id: \.self) { t in Text(Planzeit.kurz[t - 1]).tag(t) }
            }
            .pickerStyle(.segmented)
            Text(Planzeit.wochentage[tag - 1] + (tag == heuteTag ? " · heute" : ""))
                .font(.title3.weight(.semibold))
            if zeilen.isEmpty {
                Text("Kein Unterricht eingetragen").foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(zeilen.enumerated()), id: \.element.id) { i, z in
                        let laeuft = tag == heuteTag && (z.beginn ?? .max) <= jetzt && jetzt < (z.ende ?? 0)
                        HStack(spacing: 12) {
                            VStack(spacing: 0) {
                                Text("\(z.stunde + 1).").font(.headline)
                                if let b = z.beginn {
                                    Text(Planzeit.text(b)).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: 44)
                            FachMarke(fach: z.fach)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(z.fachText).font(.body.weight(.semibold))
                                if !z.zusatz.isEmpty { Text(z.zusatz).font(.footnote).foregroundStyle(.secondary) }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 12)
                        .background(laeuft ? Palette.himmel.opacity(0.14) : .clear)
                        if i < zeilen.count - 1 { Divider().padding(.leading, 68) }
                    }
                }
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }
}
