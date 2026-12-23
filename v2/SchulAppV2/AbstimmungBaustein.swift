import SwiftUI

/// Baustein „Abstimmung“: Vorlage wählen, dann stimmt die Klasse durch Tippen an der Tafel ab,
/// am eigenen Gerät über den QR-Code (`AbstimmungServer`) oder die Lehrkraft zählt Handzeichen. Es werden nur Zahlen gespeichert, keine Namen.
/// Verdeckt sieht man nur, wie viele abgestimmt haben, bis das Ergebnis gezeigt wird.
struct AbstimmungBaustein: View {
    @ObservedObject private var s = TafelSitzung.shared
    @ObservedObject private var server = AbstimmungServer.shared
    @Environment(\.tafelSkala) private var k
    @Environment(\.tafelStatisch) private var statisch
    /// Größe bereits in Bildschirmpunkten (wie bei allen Bausteinen).
    let b: TafelBaustein

    private static let farben: [Color] = [
        Color(red: 0.24, green: 0.55, blue: 0.47), Color(red: 0.75, green: 0.38, blue: 0.36), Color(red: 0.88, green: 0.64, blue: 0.22),
        Color(red: 0.33, green: 0.49, blue: 0.72), Color(red: 0.55, green: 0.43, blue: 0.67), Color(red: 0.36, green: 0.63, blue: 0.70),
        Color(red: 0.72, green: 0.45, blue: 0.25), Color(red: 0.45, green: 0.50, blue: 0.55)
    ]

    private var antworten: [String] { b.liste ?? [] }
    private var verdeckt: Bool { b.an ?? false }
    private var gesamt: Int { antworten.indices.reduce(0) { $0 + stimmen($1) } }

    private var live: Bool { server.baustein == b.id }

    private func stimmen(_ i: Int) -> Int {
        guard let z = b.zaehler, z.indices.contains(i) else { return 0 }
        return z[i]
    }

    private func fs(_ anteil: Double, _ gewicht: Font.Weight = .regular) -> Font {
        .system(size: max(9 * k, min(b.h * anteil, b.w * anteil * 0.8)), weight: gewicht)
    }

    private func setze(_ f: @escaping (inout TafelBaustein) -> Void) { s.baustein(b.id, f) }

    var body: some View {
        Group {
            if b.wahl == nil { vorlagen } else { abstimmung }
        }
        .padding(14 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Vorlagen

    private var vorlagen: some View {
        VStack(alignment: .leading, spacing: 10 * k) {
            Text("Vorlage wählen").font(fs(0.07, .bold))
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150 * k), spacing: 8 * k)], spacing: 8 * k) {
                    ForEach(AbstimmungsVorlage.alle) { v in
                        Button { waehle(v) } label: {
                            HStack(spacing: 8 * k) {
                                Image(systemName: v.symbol).foregroundStyle(Color.accentColor).frame(width: 24 * k)
                                Text(v.name).lineLimit(2).multilineTextAlignment(.leading).minimumScaleFactor(0.7)
                                Spacer(minLength: 0)
                            }
                            .font(.system(size: 17 * k, weight: .semibold))
                            .padding(.horizontal, 10 * k)
                            .frame(maxWidth: .infinity, minHeight: 58 * k)
                            .background(RoundedRectangle(cornerRadius: 10 * k).fill(Color.secondary.opacity(0.12)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func waehle(_ v: AbstimmungsVorlage) {
        setze {
            $0.wahl = v.id
            $0.text = v.frage
            $0.liste = v.antworten
            $0.zaehler = Array(repeating: 0, count: v.antworten.count)
        }
        if live { server.neueRunde() }
        s.lauf(b.id) { $0.stimmen = []; $0.bearbeiten = v.id == "eigene" }
    }

    // MARK: Abstimmen

    private var abstimmung: some View {
        let l = s.lauf(b.id)
        return VStack(spacing: b.h * 0.025) {
            TafelTextFeld(text: Binding(get: { b.text ?? "" }, set: { v in setze { $0.text = v } }),
                          schrift: fs(0.09, .bold), mehrzeilig: false)
            HStack(spacing: 14 * k) {
                VStack(spacing: b.h * 0.018) {
                    ForEach(antworten.indices, id: \.self) { i in
                        if l.bearbeiten { bearbeitenZeile(i) } else { zeile(i) }
                    }
                }
                if live && !l.bearbeiten && !statisch { qrFeld.frame(width: b.w * 0.36) }
            }
            .frame(maxHeight: .infinity)
            fuss(l)
        }
    }

    private func zeile(_ i: Int) -> some View {
        let n = stimmen(i)
        let anteil = gesamt > 0 ? Double(n) / Double(gesamt) : 0
        let farbe = Self.farben[i % Self.farben.count]
        return Button { stimme(i) } label: {
            HStack(spacing: 8 * k) {
                Text(antworten[i]).lineLimit(1).minimumScaleFactor(0.5)
                Spacer(minLength: 4 * k)
                if !verdeckt {
                    Text("\(n)").monospacedDigit().fontWeight(.bold)
                    Text("\(Int((anteil * 100).rounded())) %").monospacedDigit().foregroundStyle(.secondary)
                        .frame(minWidth: 52 * k, alignment: .trailing)
                }
            }
            .font(fs(0.062, .semibold))
            .padding(.horizontal, 14 * k)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        farbe.opacity(0.14)
                        if !verdeckt { farbe.opacity(0.45).frame(width: g.size.width * CGFloat(anteil)) }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10 * k))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.25), value: n)
        .accessibilityLabel(verdeckt ? antworten[i] : "\(antworten[i]), \(n) Stimmen")
        .accessibilityHint("Tippen zum Abstimmen")
    }

    /// QR-Code zum Mitmachen am eigenen Gerät (gleiches WLAN).
    private var qrFeld: some View {
        VStack(spacing: 6 * k) {
            if let a = server.adresse, let cg = QRCode.bild(a) {
                Image(decorative: cg, scale: 1).interpolation(.none).resizable().scaledToFit()
                    .accessibilityHidden(true)
                Text(a.replacingOccurrences(of: "http://", with: "")).font(.system(size: 15 * k, weight: .semibold)).monospaced()
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text(server.geraete.count == 1 ? "1 Gerät hat abgestimmt" : "\(server.geraete.count) Geräte haben abgestimmt")
                    .font(.system(size: 14 * k)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
            } else if let f = server.fehler {
                Image(systemName: "wifi.exclamationmark").font(.system(size: 30 * k)).foregroundStyle(.secondary)
                Text(f).font(.system(size: 15 * k)).multilineTextAlignment(.center)
            } else {
                ProgressView()
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func qrUmschalten() {
        if live { server.beenden(); return }
        // Platz für den QR-Code schaffen, damit man ihn auch von hinten scannen kann.
        setze {
            $0.w = min(Tafelbild.breite, max($0.w, 860))
            $0.h = min(Tafelbild.hoehe - 40, max($0.h, 460))
            $0.x = max(0, min($0.x, Tafelbild.breite - $0.w))
            $0.y = max(0, min($0.y, Tafelbild.hoehe - $0.h))
        }
        server.starten(b.id)
    }

    private func neu() {
        if live { server.neueRunde() }
        setze { $0.zaehler = Array(repeating: 0, count: $0.liste?.count ?? 0) }
        s.lauf(b.id) { $0.stimmen = [] }
    }

    private func bearbeitenZeile(_ i: Int) -> some View {
        HStack(spacing: 8 * k) {
            TafelTextFeld(text: Binding(get: { antworten.indices.contains(i) ? antworten[i] : "" },
                                        set: { v in setze { if $0.liste?.indices.contains(i) == true { $0.liste?[i] = v } } }),
                          schrift: fs(0.062, .semibold), mehrzeilig: false, ausrichtung: .leading)
            if antworten.count > 2 {
                Button { entferne(i) } label: { Image(systemName: "minus.circle.fill").font(fs(0.062)).foregroundStyle(.red) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Antwort entfernen")
            }
        }
        .padding(.horizontal, 14 * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 10 * k).fill(Color.secondary.opacity(0.10)))
    }

    private func fuss(_ l: TafelSitzung.Laufzeit) -> some View {
        HStack(spacing: 6 * k) {
            if l.bearbeiten {
                Button("+ Antwort") {
                    setze {
                        var a = $0.liste ?? []
                        a.append("Antwort \(a.count + 1)")
                        $0.liste = a
                        $0.zaehler = Self.passend($0.zaehler, a.count)
                    }
                }
                .buttonStyle(MiniKnopf())
                .disabled(antworten.count >= AbstimmungsVorlage.hoechstens)
                Spacer(minLength: 0)
                Button("Fertig") { s.lauf(b.id) { $0.bearbeiten = false } }.buttonStyle(MiniKnopf(aktiv: true))
            } else {
                Text(gesamt == 1 ? "1 Stimme" : "\(gesamt) Stimmen").font(.system(size: 17 * k)).monospacedDigit().foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Button(live ? "QR beenden" : "QR-Code", action: qrUmschalten).buttonStyle(MiniKnopf(aktiv: live))
                    .accessibilityLabel(live ? "Abstimmen am eigenen Gerät beenden" : "QR-Code zum Abstimmen am eigenen Gerät zeigen")
                Button("Zurück", action: letzteZurueck).buttonStyle(MiniKnopf()).disabled(l.stimmen.isEmpty)
                    .accessibilityLabel("Letzte Stimme zurücknehmen")
                Button("Neu", action: neu)
                .buttonStyle(MiniKnopf()).disabled(gesamt == 0)
                .accessibilityLabel("Alle Stimmen löschen")
                Button(verdeckt ? "Ergebnis zeigen" : "Verdecken") { setze { $0.an = !($0.an ?? false) } }
                    .buttonStyle(MiniKnopf(aktiv: verdeckt))
            }
        }
    }

    // MARK: Stimmen

    private static func passend(_ z: [Int]?, _ n: Int) -> [Int] {
        let a = z ?? []
        return (0..<n).map { a.indices.contains($0) ? a[$0] : 0 }
    }

    private func stimme(_ i: Int) {
        setze {
            var z = Self.passend($0.zaehler, $0.liste?.count ?? 0)
            guard z.indices.contains(i) else { return }
            z[i] += 1
            $0.zaehler = z
        }
        s.lauf(b.id) { $0.stimmen.append(i) }
    }

    private func letzteZurueck() {
        guard let i = s.lauf(b.id).stimmen.last else { return }
        s.lauf(b.id) { _ = $0.stimmen.popLast() }
        setze { if let z = $0.zaehler, z.indices.contains(i), z[i] > 0 { $0.zaehler?[i] -= 1 } }
    }

    private func entferne(_ i: Int) {
        setze {
            var z = Self.passend($0.zaehler, $0.liste?.count ?? 0)
            guard $0.liste?.indices.contains(i) == true else { return }
            $0.liste?.remove(at: i)
            z.remove(at: i)
            $0.zaehler = z
        }
        // Die gemerkte Reihenfolge passt nicht mehr zu den Antworten.
        s.lauf(b.id) { $0.stimmen = [] }
        // Haben schon Geräte abgestimmt, beginnt die Abstimmung mit den neuen Antworten von vorn.
        if live && !server.geraete.isEmpty { neu() }
    }
}
