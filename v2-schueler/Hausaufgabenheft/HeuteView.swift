import SwiftUI

struct HeuteView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.abrufen) private var abrufen
    @Environment(\.oeffnen) private var oeffnen
    @Environment(\.horizontalSizeClass) private var breite
    @State private var neueHA: EigeneHausaufgabe?
    @State private var loslegen = false

    private var heute: Date { Tag.start(Date()) }
    /// Nächster Schultag (heute Nachmittag zählt schon „morgen“).
    private var naechsterSchultag: Date { Schuljahr.naechsterSchultag(nach: heute) }

    private var bisNaechstenSchultag: [HAZeile] {
        heft.hausaufgaben.filter { $0.faellig >= heute && $0.faellig <= naechsterSchultag }
    }

    private var danach: [HAZeile] {
        heft.offeneHA.filter { $0.faellig > naechsterSchultag }
    }

    var body: some View {
        // Die Kacheln wachsen mit ihrem Inhalt und füllen mindestens den ganzen Bildschirm;
        // reicht der Platz nicht, lässt sich die Seite scrollen.
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    kopf
                    if let f = Schuljahr.ferien(am: heute), f.von != f.bis {
                        ferienJetzt(f)
                    }
                    if breite == .regular {
                        // iPad: Hausaufgaben groß links (darunter der Stundenplan), rechts vier Kacheln in zwei Reihen.
                        HStack(alignment: .top, spacing: 18) {
                            VStack(spacing: 18) {
                                hausaufgabenKarte
                                if heft.stundenplan != nil { StundenplanKachel() }
                            }
                            VStack(spacing: 18) {
                                taschenKarte
                                HStack(alignment: .top, spacing: 18) { probeKarte; todoKarte }
                                HStack(alignment: .top, spacing: 18) { ferienKarte; ZitatKachel() }
                            }
                        }
                        .frame(maxHeight: .infinity)
                    } else {
                        hausaufgabenKarte
                        taschenKarte
                        if heft.stundenplan != nil { StundenplanKachel() }
                        HStack(alignment: .top, spacing: 14) { probeKarte; todoKarte }
                        HStack(alignment: .top, spacing: 14) { ferienKarte; ZitatKachel() }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .top)
            }
        }
        .heftHintergrund()
        .refreshable { await abrufen() }
        .navigationTitle("Übersicht")
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $loslegen) { LoslegenView() }
        .sheet(item: $neueHA) { h in EigeneHABearbeiten(ha: h, istNeu: true) }
    }

    /// Große Begrüßung statt Leiste oben.
    private var kopf: some View {
        // Klare Ordnung wie in Apples Apps: Symbol oben, darunter großer Titel und eine graue Zeile.
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                if breite != .regular { AppSymbol(groesse: 44) }   // iPad: steht schon in der Leiste
                kopfText
            }
            Spacer(minLength: 8)
            // iPad: Einstellungen stehen in der Leiste, daher kein Knopf hier (Wunsch Manu).
            // iPhone (ohne Leiste): kleiner Knopf, sonst kämen Schüler nicht in die Einstellungen.
            if breite != .regular {
                Button { oeffnen(.mehr) } label: {
                    Image(systemName: "gearshape")
                        .font(.title3.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(HeftStil.aktuell.kachel))
                }
                .accessibilityLabel("Einstellungen")
            }
        }
    }

    private var kopfText: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(HeftStil.aktuell.titelGross ? begruessung.uppercased() : begruessung)
                .font(HeftStil.aktuell.titel).foregroundStyle(HeftStil.aktuell.titelFarbe)
                .shadow(color: HeftStil.aktuell == .neon ? .black : (HeftStil.aktuell == .anime ? Color(hex: 0x1B1B2F).opacity(0.25) : .clear),
                        radius: 0, x: HeftStil.aktuell == .fokus ? 0 : 3, y: HeftStil.aktuell == .fokus ? 0 : 3)
            Text([Date().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE"))),
                  heft.daten.klasse.map { "Klasse \($0)" }].compactMap { $0 }.joined(separator: " · "))
                .font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private var begruessung: String {
        let h = Calendar.current.component(.hour, from: Date())
        if h < 11 { return "Guten Morgen" }
        if h < 17 { return "Hallo" }
        return "Guten Abend"
    }

    // MARK: Kacheln

    private var hausaufgabenKarte: some View {
        let alle = bisNaechstenSchultag
        let fertig = alle.filter(\.erledigt).count
        let offen = alle.count - fertig
        return Kachel(titel: "Hausaufgaben", symbol: "book.fill", farbe: Palette.blau, ziel: .hausaufgaben) {
            HStack(alignment: .center) {
                GrosseZahl(wert: "\(offen)", einheit: "offen bis \(Tag.relativ(naechsterSchultag))")
                Spacer(minLength: 8)
                if !alle.isEmpty {
                    Text("\(fertig) von \(alle.count) erledigt")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                }
            }
            if alle.isEmpty {
                Text("Nichts auf 🎉").foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(alle) { z in
                        HStack(spacing: 8) {
                            Haken(an: z.erledigt) { withAnimation { heft.umschalten(z) } }
                            FachMarke(fach: z.fach)
                            Text(z.text)
                                .strikethrough(z.erledigt)
                                .foregroundStyle(z.erledigt ? .secondary : .primary)
                                .lineLimit(2)
                            Spacer(minLength: 0)
                            Text(Tag.relativ(z.faellig)).font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
            if !danach.isEmpty {
                Text(danach.count == 1 ? "danach noch 1 Hausaufgabe" : "danach noch \(danach.count) Hausaufgaben")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                if !heft.offeneHA.isEmpty {
                    Button { loslegen = true } label: {
                        Label("Loslegen", systemImage: "play.fill").font(.callout.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                }
                Button { neueHA = EigeneHausaufgabe(fach: "Deutsch", text: "", faellig: naechsterSchultag) } label: {
                    ViewThatFits(in: .horizontal) {
                        Label("Eigene Hausaufgabe", systemImage: "plus.circle")
                        Label("Eigene", systemImage: "plus.circle")
                    }
                    .font(.callout.weight(.semibold)).lineLimit(1)
                }
                .accessibilityLabel("Eigene Hausaufgabe")
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                Spacer(minLength: 0)
            }
            if let d = heft.daten.letzterAbruf {
                // So sieht man ohne Internet, wie alt die Liste ist.
                Text("Zuletzt geladen: \(Tag.relativ(d)), \(d.formatted(date: .omitted, time: .shortened)) Uhr")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var probeKarte: some View {
        let p = heft.kommendeProben.first
        return Kachel(titel: "Nächste Probe", symbol: "doc.text.fill", farbe: Palette.ocker, ziel: .proben) {
            if let p {
                let n = Tag.tage(bis: p.datum)
                GrosseZahl(wert: n == 0 ? "Heute" : "\(n)", einheit: n == 0 ? "" : (n == 1 ? "Tag" : "Tage"))
                Text([p.fach, p.thema].filter { !$0.isEmpty }.joined(separator: ": "))
                    .font(.headline).lineLimit(2)
                Text(Tag.lang(p.datum)).font(.subheadline).foregroundStyle(.secondary)
                if let q = heft.kommendeProben.dropFirst().first {
                    Spacer(minLength: 0)
                    Text("danach: \(q.fach) · \(Tag.kurz(q.datum))").font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                GrosseZahl(wert: "–", einheit: "")
                Text("Keine angekündigt").foregroundStyle(.secondary)
            }
        }
    }

    /// Tasche packen; darunter, was heute im Lernplan steht.
    private var taschenKarte: some View {
        let dinge = heft.packFaecher + heft.daten.taschenDinge
        let drin = dinge.filter(heft.istGepackt).count
        let lernen = heft.lernenHeute
        return Kachel(titel: "Tasche für \(Tag.relativ(heft.packTag))", symbol: "backpack.fill", farbe: Palette.petrol, ziel: .tasche) {
            Text(dinge.isEmpty || drin < dinge.count ? "\(drin) von \(dinge.count) eingepackt" : "Alles eingepackt")
                .font(.headline)
            if !heft.packFaecher.isEmpty {
                Text(heft.packFaecher.joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
            ForEach(lernen.prefix(3), id: \.schritt.id) { l in
                HStack(spacing: 8) {
                    Haken(an: false) { withAnimation { heft.lernschrittUmschalten(l.schritt, l.probe) } }
                    Text("\(Faecher.kurz(l.probe.fach)): \(l.schritt.text)").lineLimit(2)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var todoKarte: some View {
        let offen = heft.offeneToDos
        return Kachel(titel: "To-do", symbol: "checkmark.square", farbe: Palette.salbei, ziel: .todo) {
            GrosseZahl(wert: "\(offen.count)", einheit: "offen")
            if offen.isEmpty {
                Text("Alles erledigt 🎉").foregroundStyle(.secondary)
            }
            ForEach(offen.prefix(3)) { t in
                HStack(spacing: 8) {
                    Image(systemName: "circle").foregroundStyle(.secondary)
                    Text(t.text).lineLimit(1)
                    Spacer(minLength: 0)
                    if let d = t.datum {
                        Text(Tag.relativ(d)).font(.caption).foregroundStyle(d < heute ? Palette.terrakotta : Color.secondary)
                    }
                }
            }
            if offen.count > 3 {
                Text("und \(offen.count - 3) weitere").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var ferienKarte: some View {
        if let f = Schuljahr.naechsteFerien(ab: heute) {
            Kachel(titel: f.name, symbol: "sun.max.fill", farbe: Palette.senf, ziel: nil) {
                if f.von <= heute {
                    GrosseZahl(wert: "Jetzt!", einheit: "")
                    Text("bis \(Tag.kurz(f.bis))").foregroundStyle(.secondary)
                } else {
                    let n = Schuljahr.schultage(bis: f.von, ab: heute)
                    GrosseZahl(wert: "\(n)", einheit: n == 1 ? "Schultag" : "Schultage")
                    Text(f.von == f.bis ? Tag.kurz(f.von) : "\(Tag.kurz(f.von)) bis \(Tag.kurz(f.bis))")
                        .foregroundStyle(.secondary)
                }
            }
        } else {
            Color.clear.frame(height: 0)
        }
    }

    /// In den Ferien: großer Gruß statt Hausaufgaben.
    private func ferienJetzt(_ f: Schuljahr.Ferien) -> some View {
        let schule = Schuljahr.naechsterSchultag(nach: f.bis)
        let n = Tag.tage(bis: schule)
        return Karte {
            VStack(spacing: 8) {
                Text("☀️").font(.system(size: 56))
                Text("Schöne \(f.name)!").font(.title2.bold())
                Text(n == 1 ? "Morgen geht die Schule wieder los." : "Noch \(n) Tage bis zur Schule (\(Tag.kurz(schule))).")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// Große, antippbare Kachel der Übersicht: farbiges Symbol, Titel, Pfeil; ein Tipp öffnet den Bereich.
struct Kachel<Inhalt: View>: View {
    let titel: String
    let symbol: String
    let farbe: Color
    let ziel: HauptView.Reiter?
    @ViewBuilder var inhalt: Inhalt
    @Environment(\.oeffnen) private var oeffnen

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            KachelKopf(titel: titel, symbol: symbol, farbe: farbe, pfeilZeigen: ziel != nil)
            inhalt
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .kachelHintergrund(20)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture { if let ziel { oeffnen(ziel) } }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(ziel != nil ? .isButton : [])
    }
}

/// Kopf einer Kachel: farbiges Symbol, Titel, bei Bedarf Pfeil.
struct KachelKopf: View {
    let titel: String
    let symbol: String
    let farbe: Color
    var pfeilZeigen = false

    private var zeichen: some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Palette.symbolWeiss)
            .frame(width: 28, height: 28)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(farbe)
                .environment(\.colorScheme, .light))
    }
    private var titelText: some View {
        Text(HeftStil.aktuell.titelGross ? titel.uppercased() : titel).font(HeftStil.aktuell.kachelTitel).lineLimit(1)
    }
    @ViewBuilder private var pfeil: some View {
        if pfeilZeigen {
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
    }

    var body: some View {
        // Schmale Kachel (iPad im Hochformat): Titel unter das Symbol, statt ihn zu kürzen.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                zeichen
                titelText
                Spacer(minLength: 0)
                pfeil
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack { zeichen; Spacer(minLength: 0); pfeil }
                titelText.minimumScaleFactor(0.6)
            }
        }
    }
}

/// Große Zahl mit kleiner Einheit daneben.
struct GrosseZahl: View {
    let wert: String
    let einheit: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(wert).font(.system(size: 34, weight: .bold, design: .rounded))
                .lineLimit(1).minimumScaleFactor(0.6)
            if !einheit.isEmpty { Text(einheit).font(.subheadline).foregroundStyle(.secondary) }
        }
    }
}

/// Fortschrittsring wie in der Lehrer-App.
struct Ring: View {
    let anteil: Double
    let text: String
    var body: some View {
        ZStack {
            Circle().stroke(Color.accentColor.opacity(0.15), lineWidth: 10)
            Circle().trim(from: 0, to: max(0.001, anteil))
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(text).font(.headline.weight(.bold)).foregroundStyle(Color.accentColor)
        }
        .frame(width: 76, height: 76)
        .animation(.easeOut, value: anteil)
    }
}
