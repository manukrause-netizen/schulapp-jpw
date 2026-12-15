import SwiftUI

/// Startseite wie „Heute“ der Lehrer-App: Kacheln im Widget-Stil, Höhe nach Inhalt, in Spalten.
/// Datum und Ferien-Countdown, Hausaufgaben bis zum nächsten Schultag, Proben, To-dos.
struct HeuteView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.abrufen) private var abrufen
    @AppStorage("reiter") private var reiter: HauptView.Reiter = .heute
    @State private var neueHA: EigeneHausaufgabe?
    @State private var neuesTodo = ""
    @State private var geradeErledigt: Set<UUID> = []
    @State private var jetzt = Date()

    private var heute: Date { Tag.start(jetzt) }
    private var naechsterSchultag: Date { Schuljahr.naechsterSchultag(nach: heute) }

    /// Hausaufgaben bis zum nächsten Schultag (auch erledigte, damit der Fortschritt sichtbar ist).
    private var bisNaechstenSchultag: [HAZeile] {
        heft.hausaufgaben.filter { $0.faellig >= heute && $0.faellig <= naechsterSchultag }
    }

    private var danach: [HAZeile] { heft.offeneHA.filter { $0.faellig > naechsterSchultag } }

    var body: some View {
        ScrollView {
            KachelRaster {
                tagKarte
                hausaufgabenKarte
                if !danach.isEmpty { danachKarte }
                probenKarte
                todoKarte
            }
            .padding()
        }
        .refreshable { await abrufen() }
        .navigationTitle("Heute")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { neueHA = EigeneHausaufgabe(fach: "Deutsch", text: "", faellig: naechsterSchultag) } label: {
                    Label("Eigene Hausaufgabe", systemImage: "plus")
                }
            }
        }
        .sheet(item: $neueHA) { h in EigeneHABearbeiten(ha: h, istNeu: true) }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                jetzt = Date()
            }
        }
    }

    // MARK: Datum und Ferien

    private var tagKarte: some View {
        Karte {
            Text(jetzt.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(Locale(identifier: "de_DE"))))
                .font(.title2.bold())
            if let f = Schuljahr.ferien(am: heute) {
                Label("\(f.name) bis \(Tag.relativ(f.bis))", systemImage: "sun.max.fill").foregroundStyle(.green)
                let schule = Schuljahr.naechsterSchultag(nach: f.bis)
                let n = Tag.tage(bis: schule)
                Label(n == 1 ? "Morgen geht die Schule wieder los." : "Noch \(n) Tage bis zur Schule (\(Tag.kurz(schule)))",
                      systemImage: "backpack")
                    .foregroundStyle(.secondary)
            } else if let f = Schuljahr.naechsteFerien(ab: heute) {
                let n = Schuljahr.schultage(bis: f.von, ab: heute)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(n)").font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(Color.accentColor)
                    Text("Schultag\(n == 1 ? "" : "e") bis \(f.name == "Buß- und Bettag" ? "zum Buß- und Bettag" : "zu den \(f.name)")")
                        .font(.headline).foregroundStyle(.secondary)
                }
                Label(f.von == f.bis ? Tag.lang(f.von) : "\(Tag.kurz(f.von)) bis \(Tag.kurz(f.bis))", systemImage: "sun.max")
                    .font(.callout).foregroundStyle(.secondary)
                if let danach = Schuljahr.naechsteFerien(ab: Tag.plus(f.bis, 1)) {
                    Label("Danach: \(danach.name) ab \(danach.von.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "de_DE"))))",
                          systemImage: "calendar").font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: Hausaufgaben

    private var hausaufgabenKarte: some View {
        let alle = bisNaechstenSchultag
        let offen = alle.filter { !$0.erledigt }.count
        return Karte(titel: "Hausaufgaben bis \(Tag.relativ(naechsterSchultag))", symbol: "book",
                     oeffnen: { reiter = .hausaufgaben }) {
            if alle.isEmpty {
                Text("Nichts auf 🎉").foregroundStyle(.secondary)
            } else {
                ForEach(alle) { z in haZeile(z) }
                Divider().padding(.top, 2)
                HStack {
                    Text(offen == 0 ? "Alles erledigt 🎉" : "\(alle.count - offen) von \(alle.count) erledigt")
                        .font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    ProgressView(value: Double(alle.count - offen), total: Double(alle.count)).frame(width: 90)
                }
            }
        }
    }

    private var danachKarte: some View {
        Karte(titel: "Danach", symbol: "calendar.badge.clock", oeffnen: { reiter = .hausaufgaben }) {
            ForEach(danach.prefix(5)) { z in haZeile(z, mitDatum: true) }
            if danach.count > 5 {
                Button("\(danach.count - 5) weitere …") { reiter = .hausaufgaben }.font(.callout)
            }
        }
    }

    private func haZeile(_ z: HAZeile, mitDatum: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Button { withAnimation { heft.umschalten(z) } } label: {
                Image(systemName: z.erledigt ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(z.erledigt ? Color.accentColor : Color.secondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            RoundedRectangle(cornerRadius: 2).fill(Faecher.farbe(z.fach)).frame(width: 4).padding(.vertical, 2)
            VStack(alignment: .leading, spacing: 1) {
                Text(mitDatum ? "\(z.fach) · bis \(Tag.relativ(z.faellig))" : z.fach)
                    .font(.caption).foregroundStyle(.secondary)
                Text(z.text)
                    .strikethrough(z.erledigt)
                    .foregroundStyle(z.erledigt ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Proben

    private var probenKarte: some View {
        let bis = Tag.plus(heute, 15)
        let p = heft.kommendeProben.filter { $0.datum < bis }
        return Karte(titel: "Proben in den nächsten 2 Wochen", symbol: "doc.text.magnifyingglass", oeffnen: { reiter = .proben }) {
            if p.isEmpty { Text("Keine Proben angekündigt.").foregroundStyle(.secondary) }
            ForEach(p) { x in
                let n = Tag.tage(bis: x.datum)
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 2).fill(Faecher.farbe(x.fach)).frame(width: 4, height: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(x.fach).fontWeight(.medium).lineLimit(1)
                        if !x.thema.isEmpty { Text(x.thema).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                    }
                    Spacer()
                    Text(Tag.relativ(x.datum)).font(.callout.weight(n <= 3 ? .semibold : .regular))
                        .foregroundStyle(n <= 3 ? Color.orange : Color.secondary)
                }
            }
        }
    }

    // MARK: To-dos

    private var todoKarte: some View {
        let offen = heft.daten.todos.filter { !$0.erledigt || geradeErledigt.contains($0.id) }
            .sorted { ($0.datum ?? .distantFuture, $0.erstellt) < ($1.datum ?? .distantFuture, $1.erstellt) }
        return Karte(titel: offen.isEmpty ? "To-dos" : "To-dos (\(offen.count))", symbol: "checklist", oeffnen: { reiter = .todo }) {
            ForEach(offen.prefix(6)) { t in
                HStack {
                    Button {
                        var n = t; n.erledigt.toggle(); heft.speichere(n)
                        if n.erledigt {
                            geradeErledigt.insert(t.id)
                            Task {
                                try? await Task.sleep(nanoseconds: 1_200_000_000)
                                _ = withAnimation { geradeErledigt.remove(t.id) }
                            }
                        }
                    } label: {
                        Image(systemName: t.erledigt ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(t.erledigt ? Color.accentColor : Color.secondary)
                            .font(.title3)
                    }
                    .buttonStyle(.plain)
                    Text(t.text).strikethrough(t.erledigt).foregroundStyle(t.erledigt ? .secondary : .primary)
                    Spacer()
                    if let d = t.datum {
                        Text(Tag.relativ(d)).font(.caption).foregroundStyle(d < heute && !t.erledigt ? Color.red : Color.secondary)
                    }
                }
            }
            TextField("Neues To-do", text: $neuesTodo)
                .submitLabel(.done)
                .onSubmit {
                    let t = neuesTodo.trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty else { return }
                    heft.speichere(ToDo(text: t))
                    neuesTodo = ""
                }
        }
    }
}
