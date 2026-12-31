import SwiftUI

/// Kalender mit eigenen Terminen, Schulmanager-Abos (je Kategorie eigene Farbe) und Ferien.
/// Ansichten: Liste, Tag, Woche, Monat.
struct KalenderView: View {
    enum Ansicht: String, CaseIterable, Identifiable { case liste = "Liste", tag = "Tag", woche = "Woche", monat = "Monat"; var id: String { rawValue } }

    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @AppStorage("v2.kalenderAnsicht") private var ansicht: Ansicht = .monat
    @Environment(\.openURL) private var openURL
    @State private var datum = Tag.start(Date())
    @State private var bearbeiten: TerminAuswahl?

    struct TerminAuswahl: Identifiable {
        var termin: Termin
        var am: Date?
        var id: UUID { termin.id }
    }
    @State private var aboZeigen = false

    struct Eintrag: Identifiable {
        let id: String
        let titel: String
        let detail: String
        let farbe: Color
        var beginn: Date?
        var ende: Date?
        var termin: Termin?
        /// Tag, an dem dieser (evtl. wiederholte) Termin hier angezeigt wird.
        var am: Date?
        var ganztags: Bool { beginn == nil }
        var zeit: String { beginn.map { $0.formatted(date: .omitted, time: .shortened) } ?? "" }
    }

    private let de = Locale(identifier: "de_DE")

    private var quelle: KalenderQuelle { KalenderQuelle(store: store, abo: abo, fokus: datum) }

    // MARK: Gerüst

    var body: some View {
        VStack(spacing: 0) {
            kopf
            Divider()
            switch ansicht {
            case .liste: ListenAnsicht(kalender: quelle, ab: datum, tippen: tippen)
            case .tag: TagAnsicht(kalender: quelle, tag: datum, tippen: tippen)
            case .woche: WochenAnsicht(kalender: quelle, montag: Tag.montag(datum), tippen: tippen,
                                       tagWaehlen: { datum = $0; ansicht = .tag })
            case .monat: MonatsAnsicht(kalender: quelle, monat: datum, tippen: tippen,
                                       tagWaehlen: { datum = $0; ansicht = .tag })
            }
        }
        .navigationTitle("Kalender")
        .toolbar {
            ToolbarItem {
                Menu {
                    Button("Neu laden") { Task { await abo.laden(store.doc.einstellungen.aktiveAbos, erzwingen: true) } }
                } label: { Label("Optionen", systemImage: "ellipsis.circle") }
            }
            ToolbarItem {
                Menu {
                    Button { bearbeiten = TerminAuswahl(termin: Termin(titel: "", datum: datum)) } label: {
                        Label("Für mich (nur im Lehrerpult)", systemImage: "person")
                    }
                    Button { openURL(ProbenView.smKalender) } label: {
                        Label("Für alle (im Schulmanager)", systemImage: "person.3")
                    }
                } label: {
                    Label("Termin", systemImage: "plus.circle").labelStyle(.titleAndIcon)
                }
                .help("Neuer Termin: für dich oder für das ganze Kollegium im Schulmanager-Kalender")
            }
        }
        .sheet(item: $bearbeiten) { a in
            TerminBearbeiten(termin: a.termin, am: a.am, istNeu: !store.doc.termine.contains { $0.id == a.termin.id })
        }
        .sheet(isPresented: $aboZeigen) { KalenderAboView() }
        .task(id: store.doc.einstellungen.aktiveAbos) { await abo.laden(store.doc.einstellungen.aktiveAbos) }
    }

    private func tippen(_ e: Eintrag) { if let t = e.termin { bearbeiten = TerminAuswahl(termin: t, am: e.am) } }

    private var titel: String {
        switch ansicht {
        case .liste: return "ab " + datum.formatted(.dateTime.day().month(.wide).locale(de))
        case .tag: return datum.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(de))
        case .woche:
            let mo = Tag.montag(datum), so = Tag.plus(mo, 6)
            let kw = Tag.cal.component(.weekOfYear, from: mo)
            return "KW \(kw) · \(mo.formatted(.dateTime.day().month(.twoDigits).locale(de)))–\(so.formatted(.dateTime.day().month(.twoDigits).year().locale(de)))"
        case .monat: return datum.formatted(.dateTime.month(.wide).year().locale(de))
        }
    }

    private func blaettern(_ r: Int) {
        switch ansicht {
        case .liste: datum = Tag.plus(datum, 28 * r)
        case .tag: datum = Tag.plus(datum, r)
        case .woche: datum = Tag.plus(datum, 7 * r)
        case .monat: datum = Tag.cal.date(byAdding: .month, value: r, to: datum).map(Tag.start) ?? datum
        }
    }

    private var kopf: some View {
        VStack(spacing: 8) {
            Picker("Ansicht", selection: $ansicht) {
                ForEach(Ansicht.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 420)
            HStack {
                Button { blaettern(-1) } label: { Image(systemName: "chevron.left") }
                    .keyboardShortcut(.leftArrow, modifiers: [.command])
                Text(titel).font(.headline).frame(minWidth: 220)
                Button { blaettern(1) } label: { Image(systemName: "chevron.right") }
                    .keyboardShortcut(.rightArrow, modifiers: [.command])
                Spacer()
                if abo.laedt { ProgressView().controlSize(.small) }
                Button("Heute") { datum = Tag.start(Date()) }
                    .keyboardShortcut("t", modifiers: [.command])
            }
            .buttonStyle(.borderless)
            if let f = abo.fehler {
                Label(f, systemImage: "exclamationmark.triangle").foregroundStyle(Palette.kupfer).font(.caption)
            } else if store.doc.einstellungen.aktiveAbos.isEmpty {
                Button { aboZeigen = true } label: { Label("Kalenderabo hinzufügen …", systemImage: "link") }
                    .buttonStyle(.borderless).font(.callout)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }
}

/// Liefert die Einträge für die Ansichten.
@MainActor
struct KalenderQuelle {
    typealias Eintrag = KalenderView.Eintrag
    let store: SyncStore
    let abo: KalenderAbo
    let fokus: Date

    /// Alle Einträge eines Tages: ganztägige zuerst, dann nach Uhrzeit.
    func eintraege(am tag: Date, ferienNurBeginn: Bool = false) -> [Eintrag] {
        var z: [Eintrag] = []
        if let f = Schuljahr.ferien(am: tag), !ferienNurBeginn || Tag.gleich(f.von, tag) || Tag.gleich(tag, fokus) {
            z.append(KalenderView.Eintrag(id: "f" + f.id + Tag.iso(tag), titel: f.name, detail: "bis \(Tag.relativ(f.bis))", farbe: Palette.salbei))
        }
        let terminFarbe = KalenderFarbe.farbe(store.doc.einstellungen.eigeneTerminFarbe, standard: Palette.graublau)
        for t in store.doc.termine.aktiv where t.findetStatt(am: tag) {
            var b: Date?
            if let u = t.uhrzeit {
                let c = Tag.cal.dateComponents([.hour, .minute], from: u)
                b = Tag.cal.date(bySettingHour: c.hour ?? 0, minute: c.minute ?? 0, second: 0, of: tag)
            }
            z.append(KalenderView.Eintrag(id: t.id.uuidString, titel: t.titel, detail: t.notiz, farbe: terminFarbe,
                             beginn: b, ende: b.map { $0.addingTimeInterval(45 * 60) }, termin: t, am: tag))
        }
        for e in abo.ereignisse(am: tag) {
            // Nur Kategorie bzw. Abo-Name, nicht immer „Schulmanager“ (Abos können auch der Schulkalender sein).
            var teile: [String] = []
            if !e.kategorie.isEmpty { teile.append(e.kategorie) }
            if !e.ort.isEmpty { teile.append(e.ort) }
            z.append(KalenderView.Eintrag(id: "sm" + e.id, titel: e.istProbe ? "Klassenarbeit: \(e.titel)" : e.titel,
                             detail: teile.joined(separator: " · "),
                             farbe: KalenderFarbe.farbe(e.farbe, standard: e.istProbe ? Palette.terrakotta : Palette.kupfer),
                             beginn: e.ganztags ? nil : e.beginn, ende: e.ganztags ? nil : e.ende))
        }
        return z.sorted { a, b in
            switch (a.beginn, b.beginn) {
            case (nil, nil): return false
            case (nil, _): return true
            case (_, nil): return false
            case let (x?, y?): return x < y
            }
        }
    }

}

// MARK: - Bausteine

/// Ein Termin als farbiges Kästchen.
struct EintragChip: View {
    let e: KalenderView.Eintrag
    var kompakt = false
    /// Feste Höhe (Tagesansicht): Inhalt wird darin abgeschnitten statt überzulaufen.
    var hoehe: CGFloat? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            if !e.ganztags && !kompakt { Text(e.zeit).font(.caption2.monospacedDigit()).foregroundStyle(.secondary) }
            Text(e.titel).font(kompakt ? .caption2 : .caption).lineLimit(kompakt ? 1 : (hoehe.map { $0 < 34 ? 1 : 3 } ?? 2))
        }
        .padding(.horizontal, 5).padding(.vertical, kompakt ? 1 : 3)
        .frame(maxWidth: .infinity, maxHeight: hoehe, alignment: .topLeading)
        .frame(height: hoehe, alignment: .top)
        .clipped()
        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(e.farbe.opacity(e.ganztags ? 0.28 : 0.16)))
        .overlay(alignment: .leading) {
            if !e.ganztags { RoundedRectangle(cornerRadius: 1).fill(e.farbe).frame(width: 3) }
        }
    }
}

struct ListenAnsicht: View {
    let kalender: KalenderQuelle
    let ab: Date
    let tippen: (KalenderView.Eintrag) -> Void
    @EnvironmentObject private var store: SyncStore

    var body: some View {
        List {
            ForEach((0..<56).map { Tag.plus(ab, $0) }, id: \.self) { tag in
                let z = kalender.eintraege(am: tag, ferienNurBeginn: true)
                if !z.isEmpty {
                    Section(tag.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE")))) {
                        ForEach(z) { e in
                            Button { tippen(e) } label: {
                                HStack(spacing: 10) {
                                    RoundedRectangle(cornerRadius: 2).fill(e.farbe).frame(width: 4)
                                    Text(e.ganztags ? "ganztags" : e.zeit)
                                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 60, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(e.titel)
                                        if !e.detail.isEmpty { Text(e.detail).font(.caption).foregroundStyle(.secondary) }
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                if let t = e.termin, t.wiederholung == nil {
                                    Button("Löschen", systemImage: "trash", role: .destructive) { store.loesche(t, in: \.termine) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

struct TagAnsicht: View {
    let kalender: KalenderQuelle
    let tag: Date
    let tippen: (KalenderView.Eintrag) -> Void

    private let proStunde: CGFloat = 56
    private let links: CGFloat = 52

    /// Lage eines Termins: gleichzeitige Termine stehen nebeneinander statt übereinander.
    private struct Platz: Identifiable {
        let e: KalenderView.Eintrag
        let start: CGFloat, ende: CGFloat
        var spalte = 0, spalten = 1
        var id: String { e.id }
    }

    private func plaetze(_ es: [KalenderView.Eintrag]) -> [Platz] {
        var p = es.map { e -> Platz in
            let b = e.beginn ?? tag
            let start = CGFloat(Tag.minutenSeitMitternacht(b)) / 60
            let dauer = max(CGFloat((e.ende ?? b.addingTimeInterval(2700)).timeIntervalSince(b)) / 3600, 0.5)
            return Platz(e: e, start: start, ende: min(start + dauer, 24))
        }.sorted { ($0.start, $0.ende) < ($1.start, $1.ende) }
        var gruppe: [Int] = [], gruppenEnde: CGFloat = -1, spaltenEnde: [CGFloat] = []
        func abschliessen() {
            let n = max(1, (gruppe.map { p[$0].spalte }.max() ?? 0) + 1)
            for i in gruppe { p[i].spalten = n }
            gruppe = []; spaltenEnde = []
        }
        for i in p.indices {
            if p[i].start >= gruppenEnde { abschliessen() }
            if let frei = spaltenEnde.firstIndex(where: { $0 <= p[i].start }) {
                p[i].spalte = frei; spaltenEnde[frei] = p[i].ende
            } else {
                p[i].spalte = spaltenEnde.count; spaltenEnde.append(p[i].ende)
            }
            gruppe.append(i)
            gruppenEnde = max(gruppenEnde, p[i].ende)
        }
        abschliessen()
        return p
    }

    var body: some View {
        let alle = kalender.eintraege(am: tag)
        let ganz = alle.filter(\.ganztags), mitZeit = plaetze(alle.filter { !$0.ganztags })
        // Zeitraum wächst mit frühen oder späten Terminen mit (Standard 7–18 Uhr).
        let von = min(7, Int((mitZeit.map(\.start).min() ?? 7).rounded(.down)))
        let bis = max(18, Int((mitZeit.map(\.ende).max() ?? 18).rounded(.up)))
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if !ganz.isEmpty {
                    VStack(spacing: 4) {
                        ForEach(ganz) { e in Button { tippen(e) } label: { EintragChip(e: e) }.buttonStyle(.plain) }
                    }
                    .padding(.leading, links)
                }
                GeometryReader { geo in
                    let breite = max(geo.size.width - links, 60)
                    ZStack(alignment: .topLeading) {
                        ForEach(von...bis, id: \.self) { h in
                            HStack(alignment: .top, spacing: 6) {
                                Text("\(h):00").font(.caption2.monospacedDigit()).foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
                                Rectangle().fill(.secondary.opacity(0.2)).frame(height: 1)
                            }
                            .offset(y: CGFloat(h - von) * proStunde - 6)
                        }
                        if Tag.gleich(tag, Date()) {
                            let y = (CGFloat(Tag.minutenSeitMitternacht()) / 60 - CGFloat(von)) * proStunde
                            if y >= 0 { Rectangle().fill(Palette.terrakotta).frame(height: 2).padding(.leading, links - 2).offset(y: y) }
                        }
                        ForEach(mitZeit) { p in
                            let w = breite / CGFloat(p.spalten)
                            Button { tippen(p.e) } label: {
                                EintragChip(e: p.e, hoehe: max((p.ende - p.start) * proStunde - 2, 20))
                            }
                            .buttonStyle(.plain)
                            .frame(width: max(w - 2, 20))
                            .offset(x: links + CGFloat(p.spalte) * w, y: (p.start - CGFloat(von)) * proStunde)
                        }
                    }
                }
                .frame(height: CGFloat(bis - von) * proStunde + 12)
            }
            .padding()
        }
    }
}

struct WochenAnsicht: View {
    let kalender: KalenderQuelle
    let montag: Date
    let tippen: (KalenderView.Eintrag) -> Void
    let tagWaehlen: (Date) -> Void

    var body: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    let tag = Tag.plus(montag, i)
                    let heute = Tag.gleich(tag, Date())
                    VStack(alignment: .leading, spacing: 4) {
                        Button { tagWaehlen(tag) } label: {
                            HStack(spacing: 4) {
                                Text(tag.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "de_DE"))))
                                    .foregroundStyle(.secondary)
                                Text(tag.formatted(.dateTime.day()))
                                    .fontWeight(.semibold)
                                    .foregroundStyle(heute ? .white : .primary)
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Capsule().fill(heute ? Palette.terrakotta : .clear))
                            }
                            .font(.subheadline)
                        }
                        .buttonStyle(.plain)
                        ForEach(kalender.eintraege(am: tag)) { e in
                            Button { tippen(e) } label: { EintragChip(e: e) }.buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 10).fill(i >= 5 ? Color.secondary.opacity(0.06) : .clear))
                }
            }
            .padding()
        }
    }
}

struct MonatsAnsicht: View {
    let kalender: KalenderQuelle
    let monat: Date
    let tippen: (KalenderView.Eintrag) -> Void
    let tagWaehlen: (Date) -> Void

    private var ersterTag: Date {
        Tag.cal.date(from: Tag.cal.dateComponents([.year, .month], from: monat)).map(Tag.start) ?? monat
    }

    var body: some View {
        let start = Tag.montag(ersterTag)
        let m = Tag.cal.component(.month, from: ersterTag)
        // Im Querformat reichen sechs Wochen nicht in die Höhe: dann scrollen, statt den Kopf nach oben zu schieben.
        GeometryReader { g in
            ScrollView { raster(start, monat: m, hoehe: max(92, ((g.size.height - 46) / 6).rounded(.down))) }
        }
    }

    private func raster(_ start: Date, monat m: Int, hoehe: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) {
                    Text($0).font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 6)
            Grid(horizontalSpacing: 1, verticalSpacing: 1) {
                ForEach(0..<6, id: \.self) { w in
                    GridRow {
                        ForEach(0..<7, id: \.self) { d in
                            let tag = Tag.plus(start, w * 7 + d)
                            zelle(tag, imMonat: Tag.cal.component(.month, from: tag) == m, wochenende: d >= 5, hoehe: hoehe)
                        }
                    }
                }
            }
            .background(Color.secondary.opacity(0.15))
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
    }

    private func zelle(_ tag: Date, imMonat: Bool, wochenende: Bool, hoehe: CGFloat) -> some View {
        let z = kalender.eintraege(am: tag)
        let heute = Tag.gleich(tag, Date())
        return VStack(alignment: .leading, spacing: 2) {
            Text(tag.formatted(.dateTime.day()))
                .font(.caption.weight(heute ? .bold : .regular))
                .foregroundStyle(heute ? .white : (imMonat ? .primary : .secondary))
                .padding(.horizontal, 5).padding(.vertical, 1)
                .background(Capsule().fill(heute ? Palette.terrakotta : .clear))
            ForEach(z.prefix(3)) { e in EintragChip(e: e, kompakt: true) }
            if z.count > 3 { Text("+\(z.count - 3) weitere").font(.caption2).foregroundStyle(.secondary) }
            Spacer(minLength: 0)
        }
        .padding(3)
        .frame(maxWidth: .infinity, minHeight: hoehe, maxHeight: .infinity, alignment: .topLeading)
        .background(wochenende || !imMonat ? Color.secondary.opacity(0.05) : Color.clear)
        .background(.background)
        .opacity(imMonat ? 1 : 0.55)
        .contentShape(Rectangle())
        .onTapGesture { tagWaehlen(tag) }
    }
}

struct TerminBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    @State var termin: Termin
    /// Angetippter Tag, wenn ein Termin einer Reihe bearbeitet wird.
    let am: Date?
    let istNeu: Bool
    @State private var frage: Frage?

    enum Frage: Identifiable { case speichern, loeschen; var id: Self { self } }

    private var original: Termin? { store.doc.termine.first { $0.id == termin.id } }
    private var istSerie: Bool { !istNeu && am != nil && original?.wiederholung != nil }

    var body: some View {
        NavigationStack {
            Form {
                if istSerie, let am {
                    Label("Termin am \(am.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE")))), Teil einer Reihe",
                          systemImage: "repeat")
                        .foregroundStyle(.secondary)
                }
                TextField("Titel", text: $termin.titel)
                DatePicker("Datum", selection: $termin.datum, displayedComponents: .date)
                Toggle("Mit Uhrzeit", isOn: Binding(get: { termin.uhrzeit != nil },
                                                   set: { termin.uhrzeit = $0 ? (termin.uhrzeit ?? Date()) : nil }))
                if termin.uhrzeit != nil {
                    DatePicker("Uhrzeit", selection: Binding(get: { termin.uhrzeit ?? Date() }, set: { termin.uhrzeit = $0 }),
                               displayedComponents: .hourAndMinute)
                }
                TextField("Notiz", text: $termin.notiz, axis: .vertical).lineLimit(1...5)
                Section {
                    Picker("Wiederholen", selection: Binding(get: { termin.wiederholung ?? .keine },
                                                             set: { termin.wiederholung = $0 == .keine ? nil : $0 })) {
                        ForEach(Termin.Wiederholung.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.menu)
                    if (termin.wiederholung ?? .keine) != .keine {
                        Toggle("Endet", isOn: Binding(get: { termin.wiederholungBis != nil },
                                                      set: { termin.wiederholungBis = $0 ? (termin.wiederholungBis ?? Schuljahr.ferien.last?.von ?? termin.datum) : nil }))
                        if termin.wiederholungBis != nil {
                            DatePicker("Am", selection: Binding(get: { termin.wiederholungBis ?? termin.datum }, set: { termin.wiederholungBis = $0 }),
                                       in: termin.datum..., displayedComponents: .date)
                        }
                        Toggle("In den Ferien auslassen", isOn: Binding(get: { termin.ferienAuslassen ?? true }, set: { termin.ferienAuslassen = $0 }))
                    }
                }
                Section {
                    Label("Dieser Termin ist nur für dich sichtbar, in Lehrerpult auf deinen Geräten. Termine für alle trägst du im Schulmanager-Kalender ein.",
                          systemImage: "lock")
                        .font(.callout).foregroundStyle(.secondary)
                }
                if !istNeu {
                    Button("Termin löschen", role: .destructive) {
                        if istSerie { frage = .loeschen } else { store.loesche(termin, in: \.termine); dismiss() }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(istNeu ? "Mein Termin" : "Termin")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        termin.datum = Tag.start(termin.datum)
                        if istSerie { frage = .speichern } else { store.speichere(termin, in: \.termine); dismiss() }
                    }
                    .disabled(termin.titel.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog(frage == .loeschen ? "Wiederholten Termin löschen?" : "Wiederholten Termin ändern?",
                                isPresented: Binding(get: { frage != nil }, set: { if !$0 { frage = nil } }),
                                titleVisibility: .visible) {
                if frage == .loeschen {
                    Button("Nur diesen Termin löschen", role: .destructive) { nurDieser(loeschen: true) }
                    Button("Ganze Reihe löschen", role: .destructive) { store.loesche(termin, in: \.termine); dismiss() }
                } else {
                    Button("Nur diesen Termin") { nurDieser(loeschen: false) }
                    Button("Ganze Reihe") { store.speichere(termin, in: \.termine); dismiss() }
                }
                Button("Abbrechen", role: .cancel) { frage = nil }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 600)
        #endif
    }
}

extension TerminBearbeiten {
    /// Lässt den angetippten Tag in der Reihe aus und legt (beim Ändern) dafür einen einzelnen Termin an.
    fileprivate func nurDieser(loeschen: Bool) {
        guard let am, var serie = original else { return }
        serie.ausnahmen = (serie.ausnahmen ?? []) + [Tag.start(am)]
        store.speichere(serie, in: \.termine)
        if !loeschen {
            var einzel = termin
            einzel.id = UUID()
            if Tag.gleich(termin.datum, serie.datum) { einzel.datum = Tag.start(am) }
            einzel.wiederholung = nil
            einzel.wiederholungBis = nil
            einzel.ausnahmen = nil
            store.speichere(einzel, in: \.termine)
        }
        dismiss()
    }
}

struct KalenderAboView: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var kategorien: [KalenderKategorie] = []
    @State private var einfuegen = false
    @State private var eigeneFarbe: String?

    var body: some View {
        NavigationStack {
            Form {
                if kategorien.isEmpty || einfuegen {
                    Section {
                        TextEditor(text: $text)
                            .frame(minHeight: 140)
                            .font(.callout.monospaced())
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                        Button("Übernehmen") {
                            let jg = Set(store.klassen.compactMap(\.jahrgang))
                            let neu = KalenderKategorie.ausText(text, eigeneJahrgaenge: jg)
                            if !neu.isEmpty { kategorien = neu; einfuegen = false; text = "" }
                        }
                        .disabled(text.isEmpty)
                    } header: {
                        Text("Kalenderabos hinzufügen")
                    } footer: {
                        Text("Abo-Adresse einfügen (webcal:// oder https://), z. B. den offiziellen Schulkalender. Mehrere Adressen auf einmal gehen auch.")
                    }
                }
                if !kategorien.isEmpty {
                    Section {
                        ForEach($kategorien) { $k in
                            HStack(spacing: 12) {
                                FarbMenu(schluessel: $k.farbe, standard: k.istProbe ? Palette.terrakotta : Palette.kupfer)
                                Toggle(isOn: $k.aktiv) {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(k.name)
                                        if k.istProbe { Text("erscheint bei den Probenterminen").font(.caption).foregroundStyle(.secondary) }
                                        else if k.istFerien { Text("Ferien kennt die App schon").font(.caption).foregroundStyle(.secondary) }
                                    }
                                }
                            }
                        }
                    } header: {
                        Text("Kategorien")
                    } footer: {
                        Text("Klassenarbeiten trägst du im Schulmanager ein. Die App zeigt sie bei den Probenterminen, in „Heute“ und im Kalender, damit nichts doppelt gepflegt wird. Die Links werden verschlüsselt in deiner Sync-Datei gespeichert.")
                    }
                    Section {
                        HStack(spacing: 12) {
                            FarbMenu(schluessel: $eigeneFarbe, standard: Palette.graublau)
                            Text("Eigene Termine")
                        }
                    }
                    Section {
                        Button("Neue Liste einfügen …") { einfuegen = true }
                        Button("Alle entfernen", role: .destructive) { kategorien = [] }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Kalender-Einstellungen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        let k = kategorien, f = eigeneFarbe
                        store.aendern {
                            $0.einstellungen.kalenderKategorien = k
                            $0.einstellungen.eigeneTerminFarbe = f
                            $0.einstellungen.kalenderAbo = nil
                            $0.einstellungen.geaendert = Date()
                        }
                        Task { await abo.laden(store.doc.einstellungen.aktiveAbos, erzwingen: true) }
                        dismiss()
                    }
                }
            }
            .onAppear {
                let e = store.doc.einstellungen
                eigeneFarbe = e.eigeneTerminFarbe
                kategorien = e.kalenderKategorien ?? (e.kalenderAbo.map { [KalenderKategorie(name: "Alle Kategorien", url: $0, aktiv: true)] } ?? [])
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 560)
        #endif
    }
}
