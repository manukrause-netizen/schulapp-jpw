import SwiftUI

// Tasche packen und Lernplan (Version 2). Beides bleibt nur auf dem Gerät.

/// Ein Schritt im Lernplan einer Probe.
struct LernSchritt: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var datum: Date
    var erledigt = false
}

/// Was schon in der Tasche ist, gilt nur für einen Schultag.
struct TaschenStand: Codable, Equatable {
    var tag = ""
    var gepackt: Set<String> = []
}

extension Heft {
    // MARK: Tasche

    /// Schultag, für den gepackt wird: heute vor der ersten Stunde, sonst der nächste.
    var packTag: Date {
        let heute = Tag.start(Date())
        if Schuljahr.istSchultag(heute) {
            let beginn = stunden(tag: Tag.wochentag(heute)).compactMap(\.beginn).min() ?? 8 * 60
            if Planzeit.jetzt < beginn { return heute }
        }
        return Schuljahr.naechsterSchultag(nach: heute)
    }

    /// Fächer am Packtag laut Klassenstundenplan, jedes nur einmal.
    var packFaecher: [String] {
        var f: [String] = []
        for s in stunden(tag: Tag.wochentag(packTag)) { for x in s.faecher where !x.isEmpty && !f.contains(x) { f.append(x) } }
        return f
    }

    func istGepackt(_ ding: String) -> Bool { daten.tasche.tag == Tag.iso(packTag) && daten.tasche.gepackt.contains(ding) }

    func packen(_ ding: String) {
        var t = daten.tasche
        let tag = Tag.iso(packTag)
        if t.tag != tag { t = TaschenStand(tag: tag) }
        if t.gepackt.contains(ding) { t.gepackt.remove(ding) } else { t.gepackt.insert(ding) }
        daten.tasche = t
    }

    // MARK: Lernplan

    func lernplan(_ p: ProbenZeile) -> [LernSchritt] { (daten.lernplaene[p.id] ?? []).sorted { $0.datum < $1.datum } }

    /// Vorschlag: vier Schritte, verteilt auf die Tage bis zur Probe.
    func lernplanVorschlag(_ p: ProbenZeile) -> [LernSchritt] {
        let heute = Tag.start(Date())
        let tage = max(0, Tag.tage(bis: p.datum) - 1)
        let schritte = ["Hefteinträge und Buchseiten zusammensuchen", "Das Wichtigste auf einen Zettel schreiben",
                        "Aufgaben aus dem Heft noch einmal üben", "Abfragen lassen und kurz wiederholen"]
        return schritte.enumerated().map { i, t in LernSchritt(text: t, datum: Tag.plus(heute, tage * i / (schritte.count - 1))) }
    }

    func setzeLernplan(_ s: [LernSchritt], _ p: ProbenZeile) { daten.lernplaene[p.id] = s.isEmpty ? nil : s }

    /// Lernschritte, die heute dran oder überfällig sind.
    var lernenHeute: [(probe: ProbenZeile, schritt: LernSchritt)] {
        let heute = Tag.start(Date())
        return kommendeProben.flatMap { p in lernplan(p).filter { !$0.erledigt && $0.datum <= heute }.map { (p, $0) } }
    }

    func lernschrittUmschalten(_ s: LernSchritt, _ p: ProbenZeile) {
        guard let i = daten.lernplaene[p.id]?.firstIndex(where: { $0.id == s.id }) else { return }
        daten.lernplaene[p.id]?[i].erledigt.toggle()
    }
}

// MARK: - Tasche packen

struct TascheView: View {
    @EnvironmentObject private var heft: Heft
    @State private var neu = ""

    var body: some View {
        let faecher = heft.packFaecher, dinge = heft.daten.taschenDinge
        let alle = faecher + dinge
        let gepackt = alle.filter(heft.istGepackt).count
        List {
            if !alle.isEmpty {
                Section {
                    HStack {
                        Text(gepackt == alle.count ? "Alles drin" : "\(gepackt) von \(alle.count) eingepackt").font(.headline)
                        Spacer()
                        if gepackt == alle.count { Image(systemName: "checkmark.seal.fill").foregroundStyle(Palette.salbei).font(.title2) }
                    }
                    .frame(minHeight: 44)
                }
            }
            Section("Fächer am \(Tag.lang(heft.packTag))") {
                if faecher.isEmpty { Text("Sobald deine Klassenlehrkraft den Stundenplan freigibt, stehen hier deine Fächer.").foregroundStyle(.secondary) }
                ForEach(faecher, id: \.self) { f in
                    zeile(f) { FachMarke(fach: f); Text(f) }
                }
            }
            Section {
                ForEach(dinge, id: \.self) { d in zeile(d) { Text(d) } }
                    .onDelete { heft.daten.taschenDinge.remove(atOffsets: $0) }
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle").foregroundStyle(.secondary).frame(width: 44, height: 44)
                    TextField("z. B. Sportsachen", text: $neu).submitLabel(.done).onSubmit(hinzufuegen)
                    if !neu.isEmpty { Button("Hinzufügen", action: hinzufuegen) }
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 12))
            } header: { Text("Das brauche ich immer") } footer: { Text("Zum Löschen nach links wischen.") }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Tasche packen")
    }

    private func hinzufuegen() {
        let t = neu.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty, !heft.daten.taschenDinge.contains(t) { heft.daten.taschenDinge.append(t) }
        neu = ""
    }

    private func zeile<I: View>(_ ding: String, @ViewBuilder _ inhalt: () -> I) -> some View {
        let an = heft.istGepackt(ding)
        return HStack(spacing: 8) {
            Haken(an: an) { withAnimation { heft.packen(ding) } }
            inhalt()
            Spacer(minLength: 0)
        }
        .foregroundStyle(an ? .secondary : .primary)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation { heft.packen(ding) } }
        .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 12))
    }
}

// MARK: - Lernplan

struct LernplanView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.dismiss) private var dismiss
    let probe: ProbenZeile
    /// Bei eigenen Proben: Termin ändern.
    var bearbeiten: (() -> Void)?
    @State private var neu = ""
    @State private var neuDatum = Tag.start(Date())

    var body: some View {
        let plan = heft.lernplan(probe)
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Fach", value: probe.fach)
                    if !probe.thema.isEmpty { LabeledContent("Thema", value: probe.thema) }
                    LabeledContent("Termin", value: Tag.lang(probe.datum))
                    if let bearbeiten { Button("Termin ändern") { dismiss(); bearbeiten() } }
                }
                Section("Mein Lernplan") {
                    if plan.isEmpty {
                        Text("Lerne lieber an mehreren Tagen kurz als an einem Tag lang.").foregroundStyle(.secondary)
                        Button("Plan vorschlagen", systemImage: "wand.and.stars") { heft.setzeLernplan(heft.lernplanVorschlag(probe), probe) }
                    }
                    ForEach(plan) { s in
                        HStack(spacing: 8) {
                            Haken(an: s.erledigt) { withAnimation { heft.lernschrittUmschalten(s, probe) } }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.text).strikethrough(s.erledigt).foregroundStyle(s.erledigt ? .secondary : .primary)
                                Text(Tag.relativ(s.datum)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .onDelete { stellen in
                        var p = plan
                        p.remove(atOffsets: stellen)
                        heft.setzeLernplan(p, probe)
                    }
                }
                Section("Eigener Schritt") {
                    TextField("z. B. Vokabeln Unit 3 lernen", text: $neu, axis: .vertical).lineLimit(1...3)
                    DatePicker("Wann?", selection: $neuDatum, in: Tag.start(Date())...max(probe.datum, Tag.start(Date())), displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "de_DE"))
                    Button("Hinzufügen", systemImage: "plus.circle") {
                        heft.setzeLernplan(plan + [LernSchritt(text: neu.trimmingCharacters(in: .whitespacesAndNewlines), datum: Tag.start(neuDatum))], probe)
                        neu = ""
                    }
                    .disabled(neu.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("Probe \(probe.fach)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .presentationDetents([.large])
    }
}
