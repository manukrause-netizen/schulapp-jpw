import SwiftUI

struct ProbenView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.abrufen) private var abrufen
    @State private var bearbeiten: EigeneProbe?
    @State private var neu = false
    @State private var lernplan: ProbenZeile?

    /// Gruppen wie im Kalender: diese Woche, nächste Woche, später, nach den Ferien.
    private var gruppen: [(titel: String, proben: [ProbenZeile])] {
        let heute = Tag.start(Date())
        let wochenEnde = Tag.plus(heute, 7 - Tag.wochentag(heute))
        let ferien = Schuljahr.naechsteFerien(ab: heute)
        func titel(_ p: ProbenZeile) -> String {
            if p.datum <= wochenEnde { return "Diese Woche" }
            if let f = ferien, f.von > heute, p.datum > f.bis { return "Nach den \(f.name)" }
            if p.datum <= Tag.plus(wochenEnde, 7) { return "Nächste Woche" }
            return "Später"
        }
        var ergebnis: [(titel: String, proben: [ProbenZeile])] = []
        for p in heft.kommendeProben.sorted(by: { $0.datum < $1.datum }) {
            let t = titel(p)
            if let i = ergebnis.firstIndex(where: { $0.titel == t }) { ergebnis[i].proben.append(p) }
            else { ergebnis.append((t, [p])) }
        }
        return ergebnis
    }

    private var untertitel: String {
        guard let n = heft.kommendeProben.map(\.datum).min() else { return "keine angekündigt" }
        return "\(heft.kommendeProben.count) angekündigt · nächste \(Tag.relativ(n))"
    }

    var body: some View {
        List {
            if heft.kommendeProben.isEmpty {
                ContentUnavailableView("Keine Proben angekündigt", systemImage: "doc.text",
                                       description: Text("Probentermine deiner Klasse erscheinen hier automatisch. Eigene trägst du mit + ein."))
                    .listRowBackground(Color.clear)
            }
            ForEach(gruppen, id: \.titel) { g in
                Section {
                    ForEach(g.proben) { p in zeile(p) }
                } header: {
                    Text(g.titel)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .textCase(nil)
                        .padding(.leading, -4)
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable { await abrufen() }
        .navigationTitle("Proben")
        .modifier(Untertitel(text: untertitel))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { neu = true } label: { Label("Eigener Probentermin", systemImage: "plus.circle") }
            }
        }
        .sheet(item: $lernplan) { p in
            LernplanView(probe: p, bearbeiten: heft.eigeneProbe(p).map { e in
                // Erst das eine Blatt schließen, dann das andere öffnen.
                { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { bearbeiten = e } }
            })
        }
        .sheet(item: $bearbeiten) { p in EigeneProbeBearbeiten(probe: p, istNeu: false) }
        .sheet(isPresented: $neu) {
            EigeneProbeBearbeiten(probe: EigeneProbe(fach: "Mathematik", thema: "",
                                                     datum: Schuljahr.naechsterSchultag(nach: Date())), istNeu: true)
        }
    }

    /// Eine Zeile: Datumsfeld in Fachfarbe, „Fach · Thema“, Hinweis grau, rechts der Abstand in Tagen.
    private func zeile(_ p: ProbenZeile) -> some View {
        let n = Tag.tage(bis: p.datum)
        return HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(p.datum.formatted(.dateTime.day())).font(.headline)
                Text(p.datum.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "de_DE"))).uppercased())
                    .font(.system(size: 9, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Faecher.farbe(p.fach)))
            VStack(alignment: .leading, spacing: 2) {
                Text([p.fach, p.thema].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                let zusatz = [p.hinweis, p.eigen ? "eigener Eintrag" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
                if !zusatz.isEmpty { Text(zusatz).font(.footnote).foregroundStyle(.secondary) }
                let plan = heft.lernplan(p)
                Text(plan.isEmpty ? "Lernplan anlegen" : "Lernplan: \(plan.filter(\.erledigt).count) von \(plan.count) geschafft")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Color.accentColor)
            }
            Spacer(minLength: 8)
            Text(n == 0 ? "heute" : n == 1 ? "morgen" : "in \(n) Tagen")
                .font(.subheadline.weight(n <= 3 ? .semibold : .regular))
                .foregroundStyle(n <= 3 ? Palette.ocker : Color.secondary)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture { lernplan = p }
        .accessibilityAddTraits(.isButton)
    }
}

struct EigeneProbeBearbeiten: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.dismiss) private var dismiss
    @State var probe: EigeneProbe
    let istNeu: Bool

    var body: some View {
        NavigationStack {
            Form {
                FachWahl(fach: $probe.fach)
                Section("Thema") {
                    TextField("z. B. Bruchrechnen", text: $probe.thema, axis: .vertical).lineLimit(1...4)
                }
                DatePicker("Datum", selection: $probe.datum, displayedComponents: .date)
                    .environment(\.locale, Locale(identifier: "de_DE"))
                if !istNeu {
                    Section {
                        Button("Löschen", role: .destructive) { heft.loescheProbe(probe.id); dismiss() }
                    }
                }
            }
            .navigationTitle(istNeu ? "Eigener Probentermin" : "Probentermin ändern")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") { heft.speichere(probe); dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
