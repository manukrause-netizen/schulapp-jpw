import SwiftUI

struct HeuteView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.abrufen) private var abrufen
    @AppStorage("reiter") private var reiter: HauptView.Reiter = .heute
    @State private var neueHA: EigeneHausaufgabe?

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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let f = Schuljahr.ferien(am: heute), f.von != f.bis {
                    ferienJetzt(f)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16)], spacing: 16) {
                    hausaufgabenKarte
                    probeKarte
                    ferienKarte
                    if !heft.offeneToDos.isEmpty { todoKarte }
                }
                if !bisNaechstenSchultag.isEmpty {
                    Text("Bis \(Tag.relativ(naechsterSchultag))").font(.title3.bold()).padding(.top, 4)
                    VStack(spacing: 0) {
                        ForEach(bisNaechstenSchultag) { z in
                            HAZeileView(z: z)
                            if z.id != bisNaechstenSchultag.last?.id { Divider().padding(.leading, 104) }
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
                }
                if !danach.isEmpty {
                    Text("Danach").font(.title3.bold()).padding(.top, 4)
                    VStack(spacing: 0) {
                        ForEach(danach.prefix(4)) { z in
                            HAZeileView(z: z, mitDatum: true)
                            if z.id != danach.prefix(4).last?.id { Divider().padding(.leading, 104) }
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
                    if danach.count > 4 {
                        Button("Alle Hausaufgaben") { reiter = .hausaufgaben }
                    }
                }
            }
            .padding()
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .refreshable { await abrufen() }
        .navigationTitle(begruessung)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { neueHA = EigeneHausaufgabe(fach: "Deutsch", text: "", faellig: naechsterSchultag) } label: {
                    Label("Eigene Hausaufgabe", systemImage: "plus")
                }
            }
        }
        .sheet(item: $neueHA) { h in EigeneHABearbeiten(ha: h, istNeu: true) }
    }

    private var begruessung: String {
        let h = Calendar.current.component(.hour, from: Date())
        if h < 11 { return "Guten Morgen" }
        if h < 17 { return "Hallo" }
        return "Guten Abend"
    }

    // MARK: Karten

    private var hausaufgabenKarte: some View {
        let alle = bisNaechstenSchultag
        let offen = alle.filter { !$0.erledigt }.count
        return Karte(titel: "Bis \(Tag.relativ(naechsterSchultag))", symbol: "book") {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(offen)").font(.system(size: 44, weight: .bold, design: .rounded))
                Text("offen").foregroundStyle(.secondary)
            }
            if alle.isEmpty {
                Text("Nichts auf 🎉").foregroundStyle(.secondary)
            } else {
                Text(offen == 0 ? "Alles erledigt 🎉" : "\(alle.count - offen) von \(alle.count) erledigt")
                    .foregroundStyle(.secondary)
                ProgressView(value: Double(alle.count - offen), total: Double(alle.count))
            }
        }
        .onTapGesture { reiter = .hausaufgaben }
    }

    private var probeKarte: some View {
        let p = heft.kommendeProben.first
        return Karte(titel: "Nächste Probe", symbol: "doc.text") {
            if let p {
                let n = Tag.tage(bis: p.datum)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(n == 0 ? "Heute" : "\(n)").font(.system(size: 44, weight: .bold, design: .rounded))
                    if n > 0 { Text(n == 1 ? "Tag" : "Tage").foregroundStyle(.secondary) }
                }
                Text([p.fach, p.thema].filter { !$0.isEmpty }.joined(separator: ": ")).lineLimit(2)
                Text(Tag.lang(p.datum)).font(.caption).foregroundStyle(.secondary)
            } else {
                Text("–").font(.system(size: 44, weight: .bold, design: .rounded))
                Text("Keine angekündigt").foregroundStyle(.secondary)
            }
        }
        .onTapGesture { reiter = .proben }
    }

    @ViewBuilder private var ferienKarte: some View {
        if let f = Schuljahr.naechsteFerien(ab: heute) {
            Karte(titel: f.name, symbol: "sun.max") {
                if f.von <= heute {
                    Text("Jetzt! ☀️").font(.system(size: 44, weight: .bold, design: .rounded))
                    Text("bis \(Tag.kurz(f.bis))").foregroundStyle(.secondary)
                } else {
                    let n = Schuljahr.schultage(bis: f.von, ab: heute)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(n)").font(.system(size: 44, weight: .bold, design: .rounded))
                        Text(n == 1 ? "Schultag" : "Schultage").foregroundStyle(.secondary)
                    }
                    Text(f.von == f.bis ? Tag.kurz(f.von) : "\(Tag.kurz(f.von)) bis \(Tag.kurz(f.bis))")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var todoKarte: some View {
        Karte(titel: "To-do", symbol: "checklist") {
            ForEach(heft.offeneToDos.prefix(3)) { t in
                HStack(spacing: 8) {
                    Image(systemName: "circle").foregroundStyle(.secondary)
                    Text(t.text).lineLimit(1)
                    Spacer(minLength: 0)
                    if let d = t.datum {
                        Text(Tag.relativ(d)).font(.caption).foregroundStyle(d < heute ? Color.red : Color.secondary)
                    }
                }
            }
            if heft.offeneToDos.count > 3 {
                Text("und \(heft.offeneToDos.count - 3) weitere").font(.caption).foregroundStyle(.secondary)
            }
        }
        .onTapGesture { reiter = .todo }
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
