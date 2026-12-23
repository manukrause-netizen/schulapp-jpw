import SwiftUI
import PhotosUI
import ImageIO
import UniformTypeIdentifiers
import CoreImage
import CoreImage.CIFilterBuiltins

// MARK: - Inhalt der Bausteine (wie im Whiteboard der Version 1)

/// Schriftgrößen richten sich nach der Höhe des Bausteins (wie „cqh“ in der Web-App).
struct BausteinInhalt: View {
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    @ObservedObject private var s = TafelSitzung.shared
    @Environment(\.tafelStatisch) private var statisch
    @Environment(\.tafelSkala) private var k
    let b: TafelBaustein
    let klasse: UUID?

    func fs(_ anteil: Double, _ gewicht: Font.Weight = .regular) -> Font {
        .system(size: max(9 * k, b.h * anteil), weight: gewicht)
    }

    private func setze(_ f: @escaping (inout TafelBaustein) -> Void) { s.baustein(b.id, f) }

    private func text(_ standard: String = "") -> Binding<String> {
        Binding(get: { b.text ?? standard }, set: { v in setze { $0.text = v } })
    }

    var body: some View {
        Group {
            switch b.typ {
            case .uhr: uhr
            case .countdown: countdown
            case .text:
                TafelTextFeld(text: text(), schrift: fs(b.schrift ?? 0.18, .heavy), mehrzeilig: true)
                    .padding(12 * k)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .bild: BildBaustein(b: b)
            case .qr: qr
            case .heute: HeuteBaustein(b: b, klasse: klasse)
            case .phase: phase
            case .ampel: ampel
            case .punkte: punkte
            case .timer: timer
            case .wuerfel: wuerfel
            case .gluecksrad: GluecksradBaustein(b: b, klasse: klasse)
            case .kopfrechnen: kopfrechnen
            case .klang: klang
            case .ziel: ziel
            case .dienste: dienste
            case .stimmung: stimmung
            case .abstimmung: AbstimmungBaustein(b: b)
            case .geraeusch: geraeusch
            case .fertig: fertig
            case .gruppen: gruppen
            case .notiz:
                TafelTextFeld(text: text("Notiz"), schrift: fs(0.11), mehrzeilig: true, ausrichtung: .leading)
                    .padding(14 * k)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .foregroundStyle(Color(white: 0.1))
            }
        }
        .foregroundStyle(Color(white: 0.1))
        .environment(\.colorScheme, .light)
    }

    // MARK: Uhr, Countdown

    private static let uhrzeit: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "de_DE"); f.dateFormat = "HH:mm"; return f }()
    private static let datum: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "de_DE"); f.dateFormat = "EEEE, d. MMMM"; return f }()

    private var uhr: some View {
        TimelineView(.periodic(from: .now, by: 1)) { c in
            VStack(spacing: b.h * 0.03) {
                Text(Self.uhrzeit.string(from: c.date)).font(fs(0.46, .bold)).monospacedDigit()
                Text(Self.datum.string(from: c.date)).font(fs(0.12, .semibold)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .minimumScaleFactor(0.3)
        }
    }

    private var countdownZiel: Date {
        let t = (b.uhrzeit ?? "08:45").split(separator: ":").compactMap { Int($0) }
        return Calendar.current.date(bySettingHour: t.first ?? 0, minute: t.count > 1 ? t[1] : 0, second: 0, of: Date()) ?? Date()
    }

    private var countdown: some View {
        VStack(spacing: b.h * 0.03) {
            TafelTextFeld(text: text("Wochenplan"), schrift: fs(0.3, .heavy), mehrzeilig: false)
            HStack(spacing: 8 * k) {
                Text("bis")
                if statisch {
                    Text(b.uhrzeit ?? "08:45")
                } else {
                    DatePicker("Uhrzeit", selection: Binding(get: { countdownZiel }, set: { d in
                        setze { $0.uhrzeit = Self.uhrzeit.string(from: d) }
                    }), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "de_DE"))
                }
                Text("Uhr")
            }
            .font(fs(0.11, .bold))
            TimelineView(.periodic(from: .now, by: 1)) { c in
                let rest = countdownZiel.timeIntervalSince(c.date)
                Text(rest > 0 ? "noch " + (rest > 3600 ? "\(Int(rest) / 3600) h \(Int(rest) % 3600 / 60) min" : Self.mmss(rest) + " min") : "Zeit ist um")
                    .font(fs(0.1, .semibold)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .padding(10 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    static func mmss(_ s: Double) -> String {
        let t = max(0, Int(s.rounded(.up)))
        return String(format: "%d:%02d", t / 60, t % 60)
    }

    // MARK: QR-Code

    private var qr: some View {
        VStack(spacing: b.h * 0.03) {
            if let link = b.link, !link.isEmpty, let cg = QRCode.bild(link) {
                Image(decorative: cg, scale: 1).interpolation(.none).resizable().scaledToFit()
            } else {
                Text("Link eingeben").font(fs(0.06)).foregroundStyle(.secondary).frame(maxHeight: .infinity)
            }
            if !statisch {
                TextField("https://…", text: Binding(get: { b.link ?? "" }, set: { v in setze { $0.link = v } }))
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 15 * k))
                    #if os(iOS)
                    .keyboardType(.URL).textInputAutocapitalization(.never)
                    #endif
                    .autocorrectionDisabled()
            }
        }
        .padding(14 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Arbeitsphase, Ampel

    private var phase: some View {
        let p = TafelPhase(rawValue: b.wahl ?? "EA") ?? .EA
        return VStack(spacing: b.h * 0.03) {
            Group {
                if p.personen == 0 {
                    Image(systemName: "speaker.slash.fill").resizable().scaledToFit()
                } else {
                    Leute(anzahl: p.personen)
                }
            }
            .foregroundStyle(Color.accentColor)
            .frame(height: b.h * 0.34)
            Text(p.name).font(fs(0.17, .bold)).lineLimit(1).minimumScaleFactor(0.5)
            HStack(spacing: 4 * k) {
                ForEach(TafelPhase.allCases, id: \.self) { q in
                    Button(q.rawValue) { setze { $0.wahl = q.rawValue } }.buttonStyle(MiniKnopf(aktiv: q == p))
                }
            }
        }
        .padding(10 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var ampel: some View {
        let d = min(b.w - 40 * k, (b.h - 50 * k) / 3)
        return VStack(spacing: 10 * k) {
            ForEach([("r", Color.red, "Rot: Stopp"), ("y", Color.yellow, "Gelb: leise"), ("g", Color.green, "Grün: los")], id: \.0) { farbe, c, l in
                Button { setze { $0.wahl = farbe } } label: {
                    Circle().fill(c.opacity(b.wahl == farbe ? 1 : 0.18))
                        .frame(width: max(10 * k, d), height: max(10 * k, d))
                        .shadow(color: b.wahl == farbe ? c.opacity(0.7) : .clear, radius: 12 * k)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(l)
            }
        }
        .padding(.vertical, 14 * k).padding(.horizontal, 12 * k)
        .background(RoundedRectangle(cornerRadius: 22 * k).fill(Color(white: 0.16)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Punktestand

    private var punkte: some View {
        let teams = b.teams ?? []
        return HStack(spacing: 8 * k) {
            ForEach(Array(teams.enumerated()), id: \.offset) { i, t in
                VStack(spacing: b.h * 0.02) {
                    TafelTextFeld(text: Binding(get: { t.name }, set: { v in setze { if i < ($0.teams?.count ?? 0) { $0.teams?[i].name = v } } }),
                                  schrift: fs(0.09, .semibold), mehrzeilig: false)
                    Text("\(t.punkte)").font(fs(0.3, .bold)).monospacedDigit()
                    HStack(spacing: 4 * k) {
                        Button("−") { setze { if i < ($0.teams?.count ?? 0) { $0.teams![i].punkte = max(0, $0.teams![i].punkte - 1) } } }
                            .accessibilityLabel("Punkt abziehen")
                        Button("+") { setze { if i < ($0.teams?.count ?? 0) { $0.teams![i].punkte += 1 } } }
                            .accessibilityLabel("Punkt dazu")
                    }
                    .buttonStyle(MiniKnopf())
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(10 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Timer

    private var timer: some View {
        let l = s.lauf(b.id)
        let gesamt = Double((b.minuten ?? 5) * 60)
        return VStack(spacing: b.h * 0.03) {
            TimelineView(.periodic(from: .now, by: 0.25)) { c in
                let rest = l.timerLaeuft ? max(0, (l.ende ?? c.date).timeIntervalSince(c.date)) : (l.rest ?? gesamt)
                ZStack {
                    Circle().stroke(Color.secondary.opacity(0.15), lineWidth: b.h * 0.035)
                    Circle().trim(from: 0, to: max(0, min(1, rest / max(gesamt, 1))))
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: b.h * 0.035, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(Self.mmss(rest)).font(fs(0.17, .bold)).monospacedDigit()
                }
                .frame(width: b.h * 0.48, height: b.h * 0.48)
            }
            HStack(spacing: 4 * k) {
                ForEach([1, 3, 5, 10, 15], id: \.self) { m in
                    Button("\(m)′") {
                        setze { $0.minuten = m }
                        s.lauf(b.id) { $0.timerLaeuft = false; $0.rest = nil }
                    }
                    .buttonStyle(MiniKnopf(aktiv: b.minuten == m))
                }
            }
            HStack(spacing: 4 * k) {
                Button(l.timerLaeuft ? "Pause" : "Start") {
                    s.lauf(b.id) { z in
                        if z.timerLaeuft {
                            z.rest = max(0, (z.ende ?? Date()).timeIntervalSinceNow); z.timerLaeuft = false
                        } else {
                            let rest = (z.rest ?? 0) > 0 ? z.rest! : gesamt
                            z.ende = Date().addingTimeInterval(rest); z.timerLaeuft = true
                        }
                    }
                }
                Button("Zurück") { s.lauf(b.id) { $0.timerLaeuft = false; $0.rest = nil } }
            }
            .buttonStyle(MiniKnopf())
        }
        .padding(8 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Würfel

    private var wuerfel: some View {
        let l = s.lauf(b.id)
        let n = b.anzahl ?? 2
        let g = min(b.h * 0.55, (b.w - 60 * k) / CGFloat(n) - 10 * k)
        return Button {
            Task { @MainActor in
                for _ in 0..<9 {
                    s.lauf(b.id) { $0.wuerfel = [Int.random(in: 1...6), Int.random(in: 1...6)] }
                    try? await Task.sleep(nanoseconds: 70_000_000)
                }
            }
        } label: {
            VStack(spacing: b.h * 0.05) {
                HStack(spacing: b.w * 0.06) {
                    ForEach(0..<n, id: \.self) { i in Wuerfel(wert: l.wuerfel[min(i, 1)]).frame(width: max(20 * k, g), height: max(20 * k, g)) }
                }
                Text("Tippen zum Würfeln").font(fs(0.08)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Würfeln")
    }

    // MARK: Kopfrechnen

    private var kopfrechnen: some View {
        let l = s.lauf(b.id)
        let stufe = b.wahl ?? "1x1"
        return VStack(spacing: b.h * 0.05) {
            (Text((l.aufgabe.isEmpty ? "?" : l.aufgabe) + " = ")
             + Text(l.loesungZeigen ? l.loesung : "?").foregroundColor(l.loesungZeigen ? .accentColor : Color(white: 0.1)))
                .font(fs(0.26, .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
            HStack(spacing: 4 * k) {
                Button("Neue Aufgabe") { neueAufgabe(stufe) }
                Button("Lösung") { s.lauf(b.id) { $0.loesungZeigen = true } }
            }
            .buttonStyle(MiniKnopf())
            HStack(spacing: 4 * k) {
                ForEach(Kopfrechnen.stufen, id: \.0) { k, name in
                    Button(name) { setze { $0.wahl = k }; neueAufgabe(k) }.buttonStyle(MiniKnopf(aktiv: stufe == k))
                }
            }
        }
        .padding(10 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { if l.aufgabe.isEmpty && !statisch { neueAufgabe(stufe) } }
    }

    private func neueAufgabe(_ stufe: String) {
        let a = Kopfrechnen.aufgabe(stufe)
        s.lauf(b.id) { $0.aufgabe = a.0; $0.loesung = a.1; $0.loesungZeigen = false }
    }

    // MARK: Klangkulisse

    private var klang: some View {
        let art = b.wahl ?? "brown"
        let an = s.lauf(b.id).klangAn
        let titel = ["brown": "Tiefes Rauschen (Meer)", "pink": "Regen", "white": "Weißes Rauschen"][art] ?? "Rauschen"
        return VStack(spacing: b.h * 0.05) {
            Text(titel).font(fs(0.12, .bold))
            HStack(spacing: 4 * k) {
                ForEach([("brown", "Meer"), ("pink", "Regen"), ("white", "Rauschen")], id: \.0) { k, name in
                    Button(name) {
                        setze { $0.wahl = k }
                        if an { TafelTon.shared.rauschenStarten(b.id, art: k, staerke: b.lautstaerke ?? 0.3) }
                    }
                    .buttonStyle(MiniKnopf(aktiv: art == k))
                }
            }
            if !statisch {
                Slider(value: Binding(get: { b.lautstaerke ?? 0.3 }, set: { v in
                    setze { $0.lautstaerke = v }
                    TafelTon.shared.staerke(b.id, v)
                }), in: 0...1)
                .frame(width: b.w * 0.7)
                .accessibilityLabel("Lautstärke")
            }
            Button(an ? "Stopp" : "Abspielen") {
                if an { TafelTon.shared.rauschenStoppen(b.id) } else { TafelTon.shared.rauschenStarten(b.id, art: art, staerke: b.lautstaerke ?? 0.3) }
                s.lauf(b.id) { $0.klangAn = !an }
            }
            .buttonStyle(MiniKnopf(aktiv: true))
        }
        .padding(10 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Klassenziel

    private var ziel: some View {
        let n = b.anzahl ?? 10, h = b.stand ?? 0
        let stern = min((b.w - 40 * k) / CGFloat(n) - 4 * k, b.h * 0.24)
        return VStack(spacing: b.h * 0.04) {
            TafelTextFeld(text: text(), schrift: fs(0.12, .bold), mehrzeilig: true)
            HStack(spacing: 4 * k) {
                ForEach(0..<n, id: \.self) { i in
                    Button { setze { $0.stand = h == i + 1 ? i : i + 1 } } label: {
                        Image(systemName: i < h ? "star.fill" : "star").resizable().scaledToFit()
                            .foregroundStyle(i < h ? Color.yellow : Color.secondary.opacity(0.5))
                            .frame(width: max(8 * k, stern), height: max(8 * k, stern))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(i + 1) von \(n)")
                }
            }
            Text(h >= n ? "Ziel erreicht!" : "\(h) von \(n)").font(fs(0.08, .semibold))
        }
        .padding(12 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Dienste

    private var dienste: some View {
        let p = store.tafelSchueler(klasse)
        let d = b.liste ?? []
        let o = b.versatz ?? 0
        return VStack(alignment: .leading, spacing: b.h * 0.03) {
            ForEach(Array(d.enumerated()), id: \.offset) { i, name in
                HStack {
                    TafelTextFeld(text: Binding(get: { name }, set: { v in setze { if i < ($0.liste?.count ?? 0) { $0.liste![i] = v } } }),
                                  schrift: fs(0.09, .semibold), mehrzeilig: false, ausrichtung: .leading)
                    Spacer(minLength: 6)
                    Text(p.isEmpty ? "–" : p[((i + o) % p.count + p.count) % p.count].name)
                        .font(fs(0.075, .bold)).foregroundStyle(.white)
                        .padding(.horizontal, 8 * k).padding(.vertical, 3 * k)
                        .background(RoundedRectangle(cornerRadius: 6 * k).fill(Color.accentColor))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18 * k).padding(.vertical, 14 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Stimmung

    private var stimmung: some View {
        let v = b.zaehler ?? [0, 0, 0, 0, 0]
        let g = min((b.w - 60 * k) / 5 - 8 * k, b.h * 0.45)
        return VStack(spacing: b.h * 0.04) {
            HStack(spacing: b.w * 0.03) {
                ForEach(0..<5, id: \.self) { i in
                    Button { setze { var z = $0.zaehler ?? [0, 0, 0, 0, 0]; z[i] += 1; $0.zaehler = z } } label: {
                        VStack(spacing: 2 * k) {
                            Gesicht(stufe: i).frame(width: max(16 * k, g), height: max(16 * k, g))
                            Text("\(i < v.count ? v[i] : 0)").font(fs(0.1, .bold)).monospacedDigit()
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Stimmung \(i + 1)")
                }
            }
            Text("Wie geht es dir heute? Tippen zum Abstimmen").font(fs(0.08)).foregroundStyle(.secondary)
        }
        .padding(10 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Geräuschbudget

    private var geraeusch: some View {
        let st = b.stand ?? 100
        let farbe: Color = st > 50 ? .green : st > 20 ? .orange : .red
        return VStack(spacing: b.h * 0.05) {
            Text(st > 0 ? "Geräuschbudget" : "Budget aufgebraucht").font(fs(0.13, .bold))
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule().fill(farbe).frame(width: g.size.width * CGFloat(st) / 100)
                }
            }
            .frame(height: b.h * 0.12)
            .padding(.horizontal, 20 * k)
            HStack(spacing: 4 * k) {
                Button("Zu laut (−10)") {
                    let neu = max(0, st - 10)
                    setze { $0.stand = neu }
                    if neu == 0 { TafelTon.shared.piep() }
                }
                Button("Neu starten") { setze { $0.stand = 100 } }
            }
            .buttonStyle(MiniKnopf())
        }
        .animation(.easeOut(duration: 0.3), value: st)
        .padding(10 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Wer ist fertig?

    private var fertig: some View {
        let p = store.tafelSchueler(klasse)
        let d = Set(b.liste ?? [])
        return ScrollView {
            VStack(alignment: .leading, spacing: 8 * k) {
                Text("Fertig: \(p.filter { d.contains($0.id) }.count) von \(p.count)").font(fs(0.09, .bold))
                if p.isEmpty { Text("In der Klasse sind noch keine Schüler eingetragen.").foregroundStyle(.secondary) }
                FlussLayout(abstand: 6) {
                    ForEach(p) { x in
                        Button(x.name) {
                            setze { var l = $0.liste ?? []; if l.contains(x.id) { l.removeAll { $0 == x.id } } else { l.append(x.id) }; $0.liste = l }
                        }
                        .buttonStyle(MiniKnopf(aktiv: d.contains(x.id), farbe: .green))
                    }
                }
            }
            .padding(14 * k)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Gruppen

    private var gruppen: some View {
        let p = store.tafelSchueler(klasse)
        let namen = Dictionary(p.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        let groesse = b.anzahl ?? 3
        let gr = b.gruppen ?? []
        return VStack(alignment: .leading, spacing: 8 * k) {
            HStack(spacing: 4 * k) {
                ForEach([2, 3, 4, 5], id: \.self) { n in
                    Button("\(n)er") { setze { $0.anzahl = n } }.buttonStyle(MiniKnopf(aktiv: groesse == n))
                }
                Button("Gruppen bilden") {
                    let m = p.map(\.id).shuffled()
                    let anzahl = max(1, Int((Double(m.count) / Double(groesse)).rounded()))
                    var g = Array(repeating: [String](), count: anzahl)
                    for (i, x) in m.enumerated() { g[i % anzahl].append(x) }
                    setze { $0.gruppen = g }
                }
                .buttonStyle(MiniKnopf(aktiv: true))
                .disabled(p.isEmpty)
            }
            if gr.isEmpty {
                Text(p.isEmpty ? "In der Klasse sind noch keine Schüler eingetragen." : "Noch keine Gruppen").foregroundStyle(.secondary)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 120 * k), spacing: 8 * k)], alignment: .leading, spacing: 8 * k) {
                        ForEach(Array(gr.enumerated()), id: \.offset) { i, g in
                            VStack(alignment: .leading, spacing: 2 * k) {
                                Text("Gruppe \(i + 1)").font(.system(size: 15 * k, weight: .bold))
                                ForEach(g, id: \.self) { Text(namen[$0] ?? "–").font(.system(size: 15 * k)) }
                            }
                            .padding(8 * k)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 8 * k).fill(Color.secondary.opacity(0.08)))
                        }
                    }
                }
            }
        }
        .padding(14 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Werkzeuge in der Kopfleiste

struct BausteinWerkzeuge: View {
    @ObservedObject private var s = TafelSitzung.shared
    /// Kopfleiste wird nicht mitskaliert.
    private let k: CGFloat = 1
    let b: TafelBaustein
    let klasse: UUID?
    @State private var foto: PhotosPickerItem?

    private func setze(_ f: @escaping (inout TafelBaustein) -> Void) { s.baustein(b.id, f) }

    var body: some View {
        HStack(spacing: 3 * k) {
            switch b.typ {
            case .text:
                Button("A−") { setze { $0.schrift = max(0.06, ($0.schrift ?? 0.18) - 0.03) } }.accessibilityLabel("Kleiner")
                Button("A+") { setze { $0.schrift = min(0.6, ($0.schrift ?? 0.18) + 0.03) } }.accessibilityLabel("Größer")
            case .bild:
                PhotosPicker(selection: $foto, matching: .images) { Text("Bild wählen") }
                    .onChange(of: foto) { _, neu in BildBaustein.laden(neu, in: b.id) }
            case .heute:
                Button("◀") { setze { $0.versatz = ($0.versatz ?? 0) - 1 } }.accessibilityLabel("Tag zurück")
                Button("▶") { setze { $0.versatz = ($0.versatz ?? 0) + 1 } }.accessibilityLabel("Tag vor")
                if let klasse {
                    Button("+ Hausaufgabe") {
                        let d = HeuteBaustein.schultag(b.versatz ?? 0)
                        s.neueHA = Hausaufgabe(klasse: klasse, fach: "", text: "", gestellt: Tag.start(Date()), faellig: d)
                    }
                }
            case .punkte:
                Button("+ Team") {
                    setze { var t = $0.teams ?? []; t.append(TafelTeam(name: "Team " + String(UnicodeScalar(65 + t.count).map(Character.init) ?? "X"), punkte: 0)); $0.teams = t }
                }
                if (b.teams?.count ?? 0) > 1 {
                    Button("− Team") { setze { _ = $0.teams?.popLast() } }
                }
            case .wuerfel:
                Button("1 / 2") { setze { $0.anzahl = ($0.anzahl ?? 2) == 1 ? 2 : 1 } }
            case .gluecksrad:
                Button((b.an ?? false) ? "✓ Gezogene entfernen" : "Gezogene entfernen") { setze { $0.an = !($0.an ?? false) } }
            case .ziel:
                Button("Ziel ändern") { setze { let n = ($0.anzahl ?? 10) >= 20 ? 5 : ($0.anzahl ?? 10) + 5; $0.anzahl = n; $0.stand = min($0.stand ?? 0, n) } }
            case .dienste:
                Button("+ Dienst") { setze { $0.liste = ($0.liste ?? []) + ["Neuer Dienst"] } }
                if (b.liste?.count ?? 0) > 1 { Button("− Dienst") { setze { _ = $0.liste?.popLast() } } }
                Button("Nächste Woche") { setze { $0.versatz = ($0.versatz ?? 0) + 1 } }
            case .stimmung:
                Button("Zurücksetzen") { setze { $0.zaehler = [0, 0, 0, 0, 0] } }
            case .abstimmung:
                if b.wahl != nil {
                    Button("Vorlagen") { setze { $0.wahl = nil } }.accessibilityLabel("Andere Vorlage wählen")
                    Button(s.lauf(b.id).bearbeiten ? "✓ Fertig" : "Antworten ändern") { s.lauf(b.id) { $0.bearbeiten.toggle() } }
                }
            case .fertig:
                Button("Zurücksetzen") { setze { $0.liste = [] } }
            case .notiz:
                Button("Farbe") {
                    setze { let c = TafelFarbe.notizen; $0.farbe = c[((c.firstIndex(of: $0.farbe ?? "") ?? -1) + 1) % c.count] }
                }
                .accessibilityLabel("Farbe wechseln")
            default:
                EmptyView()
            }
        }
        .buttonStyle(KopfKnopf())
        .lineLimit(1)
    }
}

// MARK: - Einzelne Bausteine mit eigenem Zustand

struct BildBaustein: View {
    @Environment(\.tafelStatisch) private var statisch
    @Environment(\.tafelSkala) private var k
    let b: TafelBaustein
    @State private var foto: PhotosPickerItem?

    var body: some View {
        Group {
            if let d = b.bild, let cg = Self.cgBild(d) {
                Image(decorative: cg, scale: 1).resizable().scaledToFit().padding(4 * k)
            } else if statisch {
                Image(systemName: "photo").font(.system(size: b.h * 0.2)).foregroundStyle(.secondary)
            } else {
                PhotosPicker(selection: $foto, matching: .images) {
                    VStack(spacing: 6 * k) {
                        Image(systemName: "photo").font(.system(size: b.h * 0.2))
                        Text("Bild wählen").font(.system(size: max(12 * k, b.h * 0.09)))
                    }
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onChange(of: foto) { _, neu in Self.laden(neu, in: b.id) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    static func cgBild(_ d: Data) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    /// Foto laden, auf höchstens 1200 px verkleinern und als JPEG speichern (wie V1).
    @MainActor
    static func laden(_ item: PhotosPickerItem?, in id: UUID) {
        guard let item else { return }
        Task { @MainActor in
            guard let d = try? await item.loadTransferable(type: Data.self), let jpg = verkleinern(d) else { return }
            TafelSitzung.shared.baustein(id) { $0.bild = jpg }
            TafelSitzung.shared.jetztSpeichern()
        }
    }

    static func verkleinern(_ d: Data) -> Data? {
        guard let src = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
        let opt: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                    kCGImageSourceThumbnailMaxPixelSize: 1200]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opt as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let ziel = CGImageDestinationCreateWithData(out as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(ziel, cg, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        return CGImageDestinationFinalize(ziel) ? out as Data : nil
    }
}

struct HeuteBaustein: View {
    @Environment(\.tafelSkala) private var k
    @EnvironmentObject private var store: SyncStore
    @EnvironmentObject private var abo: KalenderAbo
    let b: TafelBaustein
    let klasse: UUID?

    /// Schultag `n` Tage vor/nach heute (Wochenenden und Ferien übersprungen).
    static func schultag(_ n: Int) -> Date {
        var d = Tag.start(Date())
        if n > 0 { for _ in 0..<n { d = Schuljahr.naechsterSchultag(nach: d) } }
        if n < 0 { for _ in 0..<(-n) { d = Schuljahr.vorherigerSchultag(vor: d) } }
        return d
    }

    private func fs(_ a: Double, _ g: Font.Weight = .regular) -> Font { .system(size: max(9 * k, b.h * a), weight: g) }

    var body: some View {
        let o = b.versatz ?? 0
        let d = Self.schultag(o)
        let ha = klasse.map { k in
            store.doc.hausaufgaben.aktiv.filter { $0.klasse == k && Tag.gleich($0.faellig, d) }
                .sorted { a, b in
                    let ka = a.kontrolliert ?? false, kb = b.kontrolliert ?? false
                    return ka != kb ? !ka : a.fach.localizedStandardCompare(b.fach) == .orderedAscending
                }
        } ?? []
        let jg = klasse.flatMap { store.klasse($0)?.jahrgang }
        let proben = jg.map { j in abo.klassenarbeiten(jahrgang: j).filter { Tag.gleich($0.beginn, d) } } ?? []
        let naechste = ha.isEmpty && proben.isEmpty ? klasse.flatMap { k in
            store.doc.hausaufgaben.aktiv.filter { $0.klasse == k && $0.faellig > d && !($0.kontrolliert ?? false) }
                .min { $0.faellig < $1.faellig }
        } : nil
        return ScrollView {
            VStack(alignment: .leading, spacing: b.h * 0.04) {
                Text(o == 0 ? "Heute vorzuzeigen/abzugeben:" : "\(d.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE")))) vorzuzeigen/abzugeben:")
                    .font(fs(0.1, .bold)).foregroundStyle(Color.accentColor)
                if klasse == nil { Text("Lege zuerst eine Klasse an.").font(fs(0.08)).foregroundStyle(.secondary) }
                ForEach(ha) { h in
                    HStack(spacing: 10 * k) {
                        Text(Faecher.kurz(h.fach)).font(fs(0.075, .bold)).foregroundStyle(.white)
                            .padding(.horizontal, 6 * k).padding(.vertical, 2 * k)
                            .background(RoundedRectangle(cornerRadius: 6 * k).fill(FachFarbe.farbe(h.fach)))
                        Text(h.text).font(fs(0.095)).strikethrough(h.kontrolliert ?? false).opacity(h.kontrolliert ?? false ? 0.5 : 1)
                        if h.kontrolliert ?? false { Text("kontrolliert").font(fs(0.06, .semibold)).foregroundStyle(.green) }
                    }
                }
                ForEach(proben) { p in
                    HStack(spacing: 10 * k) {
                        Text("Probe").font(fs(0.075, .bold)).foregroundStyle(.white)
                            .padding(.horizontal, 6 * k).padding(.vertical, 2 * k)
                            .background(RoundedRectangle(cornerRadius: 6 * k).fill(Color.red))
                        Text(p.titel).font(fs(0.095))
                    }
                }
                if ha.isEmpty && proben.isEmpty && klasse != nil {
                    Text("Keine Hausaufgaben für \(o == 0 ? "heute" : "diesen Tag").").font(fs(0.09)).foregroundStyle(.secondary)
                    if let n = naechste {
                        Text("Als Nächstes: \(Tag.relativ(n.faellig)) · \(Faecher.kurz(n.fach)): \(n.text)").font(fs(0.075)).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 18 * k).padding(.vertical, 14 * k)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct GluecksradBaustein: View {
    @Environment(\.tafelSkala) private var k
    @EnvironmentObject private var store: SyncStore
    @ObservedObject private var s = TafelSitzung.shared
    let b: TafelBaustein
    let klasse: UUID?

    private static let farben: [Color] = [
        Color(red: 0.40, green: 0.65, blue: 0.56), Color(red: 0.70, green: 0.35, blue: 0.37), Color(red: 0.94, green: 0.84, blue: 0.40),
        Color(red: 0.50, green: 0.72, blue: 0.85), Color(red: 0.79, green: 0.63, blue: 0.86), Color(red: 0.95, green: 0.65, blue: 0.35)
    ]

    var body: some View {
        let l = s.lauf(b.id)
        let namen = store.tafelSchueler(klasse).filter { !l.raus.contains($0.id) }
        let d = max(40 * k, min(b.w - 30 * k, b.h * 0.68))
        VStack(spacing: b.h * 0.02) {
            ZStack(alignment: .top) {
                Canvas { ctx, size in
                    let r = min(size.width, size.height) / 2 - 2
                    let m = CGPoint(x: size.width / 2, y: size.height / 2)
                    let n = max(1, namen.count)
                    let seg = 2 * Double.pi / Double(n)
                    for i in 0..<n {
                        var p = Path()
                        p.move(to: m)
                        let schritte = max(4, Int(seg / 0.05))
                        for k in 0...schritte {
                            let a = Double(i) * seg + seg * Double(k) / Double(schritte)
                            p.addLine(to: CGPoint(x: m.x + r * cos(a), y: m.y + r * sin(a)))
                        }
                        p.closeSubpath()
                        ctx.fill(p, with: .color(Self.farben[i % Self.farben.count]))
                        var c = ctx
                        c.translateBy(x: m.x, y: m.y)
                        c.rotate(by: .radians((Double(i) + 0.5) * seg))
                        let schrift = max(8 * k, min(22 * r / 195, r * 0.9 * seg))
                        c.draw(Text(i < namen.count ? namen[i].name : "—").font(.system(size: schrift, weight: .semibold)).foregroundColor(Color(white: 0.1)),
                               at: CGPoint(x: r - 10 * k, y: 0), anchor: .trailing)
                    }
                }
                .frame(width: d, height: d)
                .rotationEffect(.degrees(l.drehung))
                .animation(.timingCurve(0.12, 0.7, 0.2, 1, duration: 3), value: l.drehung)
                // Zeiger oben
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 22 * k, y: 0)); p.addLine(to: CGPoint(x: 11 * k, y: 22 * k)); p.closeSubpath()
                }
                .fill(Color(white: 0.15))
                .frame(width: 22 * k, height: 22 * k)
                .offset(y: -6 * k)
            }
            Text(l.gezogen.isEmpty ? " " : l.gezogen).font(.system(size: max(10 * k, b.h * 0.07), weight: .bold))
            HStack(spacing: 4 * k) {
                Button("Drehen") { drehen(namen) }.buttonStyle(MiniKnopf(aktiv: true)).disabled(l.dreht || namen.isEmpty)
                if !l.raus.isEmpty {
                    Button("Alle zurück (\(l.raus.count))") { s.lauf(b.id) { $0.raus = []; $0.gezogen = "" } }.buttonStyle(MiniKnopf())
                }
            }
        }
        .padding(8 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func drehen(_ namen: [TafelSchueler]) {
        guard !namen.isEmpty else { return }
        let idx = Int.random(in: 0..<namen.count)
        let seg = 360 / Double(namen.count)
        let ziel = 270 - (Double(idx) + 0.5) * seg
        let alt = s.lauf(b.id).drehung
        let plus = ((ziel - alt).truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        s.lauf(b.id) { $0.drehung = alt + 1440 + plus; $0.dreht = true }
        let gezogen = namen[idx]
        let entfernen = b.an ?? false
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.1) {
            s.lauf(b.id) { z in
                z.gezogen = gezogen.name
                z.dreht = false
                if entfernen { z.raus.append(gezogen.id) }
            }
        }
    }
}

// MARK: - Kleine Bausteine der Bausteine

/// Eingabefeld, das beim Export als Bild zu normalem Text wird.
struct TafelTextFeld: View {
    @Environment(\.tafelStatisch) private var statisch
    @Binding var text: String
    let schrift: Font
    let mehrzeilig: Bool
    var ausrichtung: TextAlignment = .center

    var body: some View {
        if statisch {
            Text(text).font(schrift).multilineTextAlignment(ausrichtung)
                .frame(maxWidth: .infinity, alignment: ausrichtung == .leading ? .leading : .center)
        } else if mehrzeilig {
            TextField("", text: $text, axis: .vertical)
                .font(schrift).multilineTextAlignment(ausrichtung).textFieldStyle(.plain)
        } else {
            TextField("", text: $text)
                .font(schrift).multilineTextAlignment(ausrichtung).textFieldStyle(.plain)
        }
    }
}

/// Knöpfe auf den Bausteinen (wie „.mini“ in V1).
struct MiniKnopf: ButtonStyle {
    var aktiv = false
    var farbe: Color = .accentColor
    @Environment(\.isEnabled) private var an
    @Environment(\.tafelSkala) private var k

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17 * k, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 10 * k).padding(.vertical, 5 * k)
            .foregroundStyle(aktiv ? Color.white : Color(white: 0.15))
            .background(RoundedRectangle(cornerRadius: 8 * k).fill(aktiv ? farbe : Color.secondary.opacity(configuration.isPressed ? 0.3 : 0.14)))
            .opacity(an ? 1 : 0.4)
            .contentShape(Rectangle())
    }
}

/// Personen-Symbole für die Arbeitsphase.
struct Leute: View {
    let anzahl: Int
    var body: some View {
        Canvas { ctx, size in
            let n = min(anzahl, 6)
            let r = size.height * 0.15
            let abstand = min(size.height * 0.42, size.width / CGFloat(n + 1))
            for i in 0..<n {
                let x = size.width / 2 + (CGFloat(i) - CGFloat(n - 1) / 2) * abstand
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: size.height * 0.33 - r, width: 2 * r, height: 2 * r)), with: .foreground)
                var k = Path()
                k.addArc(center: CGPoint(x: x, y: size.height * 0.92), radius: r * 1.5, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                k.closeSubpath()
                ctx.fill(k, with: .foreground)
            }
        }
    }
}

/// Würfelseite mit Augen.
struct Wuerfel: View {
    let wert: Int
    private static let augen: [Int: [Int]] = [1: [5], 2: [1, 9], 3: [1, 5, 9], 4: [1, 3, 7, 9], 5: [1, 3, 5, 7, 9], 6: [1, 3, 4, 6, 7, 9]]

    var body: some View {
        GeometryReader { g in
            let z = g.size.width / 3
            ZStack {
                RoundedRectangle(cornerRadius: g.size.width * 0.18).fill(Color.white)
                RoundedRectangle(cornerRadius: g.size.width * 0.18).stroke(Color(white: 0.2), lineWidth: max(1.5, g.size.width * 0.03))
                ForEach(Self.augen[wert] ?? [], id: \.self) { k in
                    Circle().fill(Color(white: 0.1))
                        .frame(width: z * 0.5, height: z * 0.5)
                        .position(x: z * (CGFloat((k - 1) % 3) + 0.5), y: z * (CGFloat((k - 1) / 3) + 0.5))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Gesicht für die Stimmungsabfrage (grün = gut … rot = schlecht).
struct Gesicht: View {
    let stufe: Int
    private static let farben: [Color] = [
        Color(red: 0.20, green: 0.78, blue: 0.35), Color(red: 0.55, green: 0.83, blue: 0.35), Color(red: 1, green: 0.8, blue: 0),
        Color(red: 1, green: 0.58, blue: 0), Color(red: 1, green: 0.23, blue: 0.19)
    ]
    /// Krümmung des Mundes: positiv = Lächeln
    private static let mund: [CGFloat] = [5, 3, 0, -3, -5]

    var body: some View {
        Canvas { ctx, size in
            let s = size.width / 24
            ctx.fill(Path(ellipseIn: CGRect(x: 1.5 * s, y: 1.5 * s, width: 21 * s, height: 21 * s)), with: .color(Self.farben[stufe].opacity(0.9)))
            for x in [8.5, 15.5] {
                ctx.fill(Path(ellipseIn: CGRect(x: (x - 1.3) * s, y: 8.2 * s, width: 2.6 * s, height: 2.6 * s)), with: .color(Color(white: 0.1)))
            }
            let k = Self.mund[stufe]
            var m = Path()
            let y: CGFloat = k >= 0 ? 15 : 17
            m.move(to: CGPoint(x: 7 * s, y: y * s))
            m.addQuadCurve(to: CGPoint(x: 17 * s, y: y * s), control: CGPoint(x: 12 * s, y: (y + k) * s))
            ctx.stroke(m, with: .color(Color(white: 0.1)), style: StrokeStyle(lineWidth: 1.6 * s, lineCap: .round))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// QR-Code ohne fremde Bibliothek (Core Image).
enum QRCode {
    static func bild(_ text: String) -> CGImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        f.correctionLevel = "M"
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)) else { return nil }
        return CIContext().createCGImage(out, from: out.extent)
    }
}
