import SwiftUI

/// Neue Struktur (Design „Fokus“): Aus den Modulen werden vier Orte.
/// Jeder Ort hat Teile, die oben als Reiter erscheinen. Die Teile sind die bisherigen Module
/// (`RootView.Item`), daher funktionieren Sprünge per `modulOeffnen` unverändert weiter.
enum Ort: String, CaseIterable, Identifiable {
    case jetzt = "Jetzt", unterricht = "Unterricht", klassen = "Klassen", schreibtisch = "Schreibtisch"
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .jetzt: return "scope"
        case .unterricht: return "book.pages"
        case .klassen: return "person.2"
        case .schreibtisch: return "tray.full"
        }
    }

    var teile: [RootView.Item] {
        switch self {
        case .jetzt: return [.heute]
        case .unterricht: return [.unterricht, .tafel, .austeilen, .korrigieren]
        case .klassen: return [.schueler, .noten, .hausaufgaben, .proben, .listen, .belehrungen, .zeugnisse]
        case .schreibtisch: return [.kalender, .mail, .drive]
        }
    }

    static func von(_ item: RootView.Item) -> Ort? {
        allCases.first { $0.teile.contains(item) }
    }
}

extension RootView.Item {
    /// Name des Teils im Reiter eines Orts.
    var teilName: String {
        switch self {
        case .unterricht: return "Woche"
        case .proben: return "Proben"
        case .drive: return "Drive"
        default: return rawValue
        }
    }
}

// MARK: - Umgebung

private struct ImOrtKey: EnvironmentKey { static let defaultValue = false }
private struct SucheOeffnenKey: EnvironmentKey { static let defaultValue: () -> Void = {} }

extension EnvironmentValues {
    /// Ansicht steckt in einem Ort: eigene Klassenwahl, eigener Titel und „Schließen“ entfallen.
    var imOrt: Bool {
        get { self[ImOrtKey.self] }
        set { self[ImOrtKey.self] = newValue }
    }
    var sucheOeffnen: () -> Void {
        get { self[SucheOeffnenKey.self] }
        set { self[SucheOeffnenKey.self] = newValue }
    }
}

/// Als Blatt mit eigener Navigation, im Ort ohne (keine verschachtelten NavigationStacks).
struct NavHuelle<Inhalt: View>: View {
    @Environment(\.imOrt) private var imOrt
    @ViewBuilder let inhalt: () -> Inhalt
    var body: some View {
        if imOrt { inhalt() } else { NavigationStack { inhalt() } }
    }
}

// MARK: - Gemeinsame Klasse

/// Im Ort „Klassen“ gilt eine Klasse für alle Teile. Die Teile merken sich ihre Klasse bisher
/// je eigenem Schlüssel; beim Wechsel werden alle gesetzt.
enum OrtKlasse {
    static let schluessel = "v2.ortKlasse"
    static let alle = ["v2.notenKlasse", "v2.belehrungKlasse", "v2.haKlasse", "v2.zeugnisKlasse", "v2.qualiKlasse",
                       "v2.schuelerKlasse", "v2.heuteBeobKlasse", "v2.klassenplanKlasse"]

    static func setzen(_ id: UUID) {
        let s = id.uuidString
        let d = UserDefaults.standard
        d.set(s, forKey: schluessel)
        for k in alle where d.string(forKey: k) != s { d.set(s, forKey: k) }
    }
}

// MARK: - Kopf eines Orts

/// Kopf über dem Inhalt: Ort als großer Titel, Teile als Reiter, im Ort Klassen die Klassenwahl.
struct OrtKopf: View {
    let ort: Ort
    @Binding var selection: RootView.Item?
    @EnvironmentObject private var store: SyncStore
    @AppStorage(OrtKlasse.schluessel) private var klasseID = ""

    private var klasse: Klasse? {
        store.klassen.first { $0.id.uuidString == klasseID } ?? store.klassen.first
    }

    private var untertitel: String {
        switch ort {
        case .unterricht:
            let d = Date()
            return "KW \(Tag.cal.component(.weekOfYear, from: d)) · \(d.formatted(.dateTime.weekday(.wide).day().month(.wide)))"
        case .klassen:
            guard let k = klasse else { return "Keine Klasse angelegt" }
            let n = k.schueler?.count ?? 0
            return (k.klassenleitung == true ? "Klassenleitung" : "Fachlehrkraft") + " · \(n) Schüler"
        case .schreibtisch: return "Alles außerhalb der Klasse"
        case .jetzt: return ""
        }
    }

    private var titel: String {
        if ort == .klassen, let k = klasse { return "Klasse \(k.name)" }
        return ort.rawValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(untertitel)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    Text(titel)
                        .font(Stil.aktuell.titel())
                        .foregroundStyle(Stil.aktuell.ortFarbe(ort) ?? Color.primary)
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                Spacer(minLength: 8)
                if ort == .klassen { klassenWahl }
            }
            if ort.teile.count > 1 {
                ViewThatFits(in: .horizontal) {
                    reiter.fixedSize()
                    ScrollView(.horizontal, showsIndicators: false) { reiter.fixedSize() }
                }
            }
        }
        .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                Palette.grund
                if let f = Stil.aktuell.ortFarbe(ort) { f.opacity(0.12) }
            }
        }
        .overlay(alignment: .bottom) {
            if Stil.aktuell == .retro { Rectangle().fill(Color.primary).frame(height: 2) }
        }
        .tint(Stil.aktuell.ortFarbe(ort))
        .onAppear { if ort == .klassen, let k = klasse { OrtKlasse.setzen(k.id) } }
    }

    private var reiter: some View {
        Picker("Bereich", selection: Binding(get: { selection ?? ort.teile[0] }, set: { selection = $0 })) {
            ForEach(ort.teile) { Text($0.teilName).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    /// Klassen als Kürzel-Knöpfe, bei vielen Klassen als Menü.
    @ViewBuilder private var klassenWahl: some View {
        let ks = store.klassen
        if ks.count > 1 && ks.count <= 6 {
            HStack(spacing: 6) {
                ForEach(ks) { k in
                    let an = k.id == klasse?.id
                    Button { OrtKlasse.setzen(k.id) } label: {
                        Text(k.name)
                            .font(.headline.monospaced())
                            .frame(minWidth: 44, minHeight: 36)
                            .padding(.horizontal, 6)
                            .foregroundStyle(an ? Color.white : Color.primary)
                            .background(an ? Color.accentColor : Palette.kachel,
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Klasse \(k.name)")
                    .accessibilityAddTraits(an ? .isSelected : [])
                }
            }
        } else if ks.count > 6 {
            Picker("Klasse", selection: Binding(get: { klasse?.id ?? UUID() }, set: { OrtKlasse.setzen($0) })) {
                ForEach(ks) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.menu)
        }
    }
}

// MARK: - Ortleiste

/// Schmale Leiste am linken Rand: vier Orte, unten Suche, Eigenschaften und Sync-Status.
struct OrtLeiste: View {
    @Binding var selection: RootView.Item?
    let ungelesen: Int
    let suche: () -> Void
    @Environment(\.colorScheme) private var farbschema

    private var aktuell: Ort? { Ort.von(selection ?? .heute) }

    var body: some View {
        VStack(spacing: 6) {
            AppSymbol(groesse: 44)
                .padding(.top, 14).padding(.bottom, 10)
                .accessibilityHidden(true)
            ForEach(Ort.allCases) { o in
                knopf(o.rawValue, symbol: o.symbol, an: aktuell == o, punkt: o == .schreibtisch && ungelesen > 0,
                      farbe: Stil.aktuell.ortFarbe(o), plaettchen: Stil.aktuell.ortPlaettchen ? Stil.aktuell.plaettchenFarbe(o) : nil) {
                    if aktuell != o { selection = o.teile[0] }
                }
            }
            Spacer(minLength: 12)
            knopf("Suche", symbol: "magnifyingglass", an: false, punkt: false, aktion: suche)
                .keyboardShortcut("k", modifiers: .command)
            knopf("Eigenschaften", symbol: "gearshape", an: selection == .einstellungen, punkt: false) {
                selection = .einstellungen
            }
            SyncStatusLeiste(kompakt: true)
                .padding(.top, 2).padding(.bottom, 10)
                .environment(\.colorScheme, Stil.aktuell.leisteDunkel ? .dark : farbschema)
        }
        .frame(width: 92)
        .frame(maxHeight: .infinity)
        // Oben nicht unter die Statuszeile ziehen: sonst ist Uhrzeit/Datum auf dunkler Leiste kaum lesbar.
        .background(Stil.aktuell.leistenFlaeche.ignoresSafeArea(edges: [.bottom, .leading]))
        .overlay(alignment: .trailing) { Rectangle().fill(.quaternary).frame(width: 0.5).ignoresSafeArea() }
    }

    private func knopf(_ name: String, symbol: String, an: Bool, punkt: Bool, farbe: Color? = nil, plaettchen: Color? = nil,
                       aktion: @escaping () -> Void) -> some View {
        let stil = Stil.aktuell
        // Zirkus: Ortsfarbe; Retro: Schwarz/Weiß; sonst Hauptfarbe.
        let aktivFlaeche: Color = farbe ?? stil.leisteAktivFlaeche ?? (stil == .retro ? .white : Color.accentColor.opacity(0.12))
        let aktivSchrift: Color = farbe != nil ? .white : (stil.leisteAktivSchrift ?? (stil == .retro ? .black : Color.accentColor))
        let ruhig: Color = stil.leisteDunkel ? (farbe ?? Color.white.opacity(0.7)) : Color.secondary
        return 
        Button(action: aktion) {
            VStack(spacing: 4) {
                Group {
                    if let plaettchen {
                        // Pult Klassisch: weißes Symbol auf gedecktem Farbplättchen.
                        Image(systemName: symbol)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Palette.symbolWeiss)
                            .frame(width: 32, height: 32)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(plaettchen))
                    } else {
                        Image(systemName: symbol)
                            .font(.system(size: 20, weight: an ? .semibold : .regular))
                            .frame(height: 24)
                    }
                }
                    .overlay(alignment: .topTrailing) {
                        if punkt {
                            Circle().fill(Palette.terrakotta).frame(width: 8, height: 8).offset(x: 6, y: -2)
                        }
                    }
                Text(name)
                    .font(stil.istKreidetafel ? .custom("ChalkboardSE-Regular", size: 11)
                          : .system(size: 11, weight: an ? .semibold : .regular, design: stil.istHolzpult ? .serif : .default))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(an ? aktivSchrift : ruhig)
            .frame(width: 76, height: 60)
            .background(an ? aktivFlaeche : .clear,
                        in: RoundedRectangle(cornerRadius: stil == .retro ? 4 : 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}

// MARK: - Zeugnisse (Teil im Ort Klassen)

struct ZeugnisseTeil: View {
    @AppStorage("v2.zeugnisTeil") private var quali = false
    var body: some View {
        Group {
            if quali { QualiView() } else { ZeugnisErstellungView() }
        }
        .bereichsWahl {
            Picker("Bereich", selection: $quali) {
                Text("Zeugniserstellung").tag(false)
                Text("Qualimodus").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 360)
        }
    }
}

// MARK: - Suche

/// Ein Feld für alles: Schüler, Klassen, Hausaufgaben und Funktionen (⌘K).
struct SucheBlatt: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let oeffnen: (RootView.Item) -> Void
    @State private var text = ""
    @FocusState private var fokus: Bool

    private struct Treffer: Identifiable {
        let id = UUID()
        let titel: String
        let unter: String
        let symbol: String
        let aktion: () -> Void
    }

    private var treffer: [Treffer] {
        let q = text.trimmingCharacters(in: .whitespaces)
        func passt(_ s: String) -> Bool { q.isEmpty || s.localizedCaseInsensitiveContains(q) }
        var t: [Treffer] = []
        for item in Ort.allCases.flatMap(\.teile) where passt(item.rawValue) || passt(item.teilName) {
            let o = Ort.von(item)?.rawValue ?? ""
            t.append(.init(titel: item.teilName, unter: "Funktion · \(o)", symbol: item.symbol) { oeffnen(item) })
        }
        if passt("Lehrnachweis") {
            t.append(.init(titel: "Lehrnachweis", unter: "Funktion · Unterricht", symbol: "doc.richtext") { oeffnen(.unterricht) })
        }
        guard !q.isEmpty else { return t }
        for k in store.klassen {
            if passt(k.name) || passt("Klasse \(k.name)") {
                t.append(.init(titel: "Klasse \(k.name)", unter: k.faecher.joined(separator: " · "), symbol: "person.2") {
                    OrtKlasse.setzen(k.id); oeffnen(.schueler)
                })
            }
            for s in k.schuelerSortiert where passt("\(s.vorname) \(s.nachname)") {
                t.append(.init(titel: "\(s.vorname) \(s.nachname)", unter: "Schüler · \(k.name)", symbol: "person") {
                    OrtKlasse.setzen(k.id); oeffnen(.schueler)
                })
            }
        }
        for h in store.doc.hausaufgaben.aktiv.sorted(by: { $0.faellig > $1.faellig }) where passt(h.text) {
            let k = store.klasse(h.klasse)
            t.append(.init(titel: h.text, unter: "Hausaufgabe · \(k?.name ?? "") \(h.fach) · \(h.faellig.formatted(.dateTime.day().month()))",
                           symbol: "pencil.and.list.clipboard") {
                if let k { OrtKlasse.setzen(k.id) }
                oeffnen(.hausaufgaben)
            })
        }
        return Array(t.prefix(40))
    }

    var body: some View {
        NavigationStack {
            List(treffer) { e in
                Button { e.aktion(); dismiss() } label: {
                    HStack(spacing: 12) {
                        Image(systemName: e.symbol).foregroundStyle(Color.accentColor).frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.titel).foregroundStyle(.primary).lineLimit(1)
                            Text(e.unter).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
            .searchable(text: $text, placement: .automatic, prompt: "Schüler, Klasse, Hausaufgabe, Funktion")
            .navigationTitle("Suche")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Schließen") { dismiss() } } }
        }
        .frame(minWidth: 480, minHeight: 520)
    }
}
