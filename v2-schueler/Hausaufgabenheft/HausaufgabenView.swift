import SwiftUI

struct HausaufgabenView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.abrufen) private var abrufen
    @State private var erledigteZeigen = false
    @State private var bearbeiten: EigeneHausaufgabe?
    @State private var neu = false
    @State private var loslegen = false

    private var liste: [HAZeile] {
        let heute = Tag.start(Date())
        return erledigteZeigen
            ? Array(heft.hausaufgaben.filter(\.erledigt).reversed())
            : heft.hausaufgaben.filter { !$0.erledigt && $0.faellig >= heute }
    }

    /// Offen: diese Woche je Tag („Heute“, „Morgen“, „Freitag, 18. Dezember“), danach je Woche.
    /// Erledigt: je Tag, neueste zuerst.
    private var gruppen: [(titel: String, sortierung: Date, mitDatum: Bool, eintraege: [HAZeile])] {
        let heute = Tag.start(Date())
        let wochenEnde = Tag.plus(heute, 7 - Tag.wochentag(heute))   // Sonntag dieser Woche
        func gruppe(_ z: HAZeile) -> (String, Date, Bool) {
            let d = z.faellig
            if erledigteZeigen || d <= wochenEnde { return (Self.tagTitel(d), d, false) }
            let woche = (Tag.tage(bis: d) - Tag.tage(bis: wochenEnde) - 1) / 7
            let beginn = Tag.plus(wochenEnde, 1 + 7 * woche)
            return (woche == 0 ? "Nächste Woche" : woche == 1 ? "Übernächste Woche" : "Später", woche >= 2 ? Tag.plus(wochenEnde, 15) : beginn, true)
        }
        var reihen: [String: (Date, Bool, [HAZeile])] = [:]
        for z in liste {
            let (t, s, m) = gruppe(z)
            reihen[t, default: (s, m, [])].2.append(z)
        }
        let g = reihen.map { (titel: $0.key, sortierung: $0.value.0, mitDatum: $0.value.1,
                              eintraege: $0.value.2.sorted { $0.faellig < $1.faellig }) }
        return erledigteZeigen ? g.sorted { $0.sortierung > $1.sortierung } : g.sorted { $0.sortierung < $1.sortierung }
    }

    static func tagTitel(_ d: Date) -> String {
        let r = Tag.relativ(d)
        if r == "heute" || r == "morgen" || r == "gestern" { return r.prefix(1).uppercased() + r.dropFirst() }
        return d.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE")))
    }

    var body: some View {
        List {
            Picker("Anzeige", selection: $erledigteZeigen) {
                Text("Offen").tag(false)
                Text("Erledigt").tag(true)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            if !erledigteZeigen && !liste.isEmpty {
                Button { loslegen = true } label: {
                    Label("Loslegen", systemImage: "play.fill").font(.headline).frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.borderedProminent)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            if liste.isEmpty {
                ContentUnavailableView(erledigteZeigen ? "Noch nichts erledigt" : "Keine Hausaufgaben",
                                       systemImage: "book",
                                       description: Text(erledigteZeigen ? "Abgehakte Hausaufgaben erscheinen hier."
                                                         : "Deine Lehrkräfte tragen Hausaufgaben ein. Eigene trägst du mit + ein."))
                    .listRowBackground(Color.clear)
            }
            ForEach(gruppen, id: \.titel) { g in
                Section {
                    ForEach(g.eintraege) { z in
                        HAZeileView(z: z, mitDatum: g.mitDatum)
                            .listRowInsets(EdgeInsets())
                            .contentShape(Rectangle())
                            .onTapGesture { if let h = heft.eigeneHA(z) { bearbeiten = h } }
                            .swipeActions {
                                if z.eigen, let h = heft.eigeneHA(z) {
                                    Button(role: .destructive) { heft.loescheHA(h.id) } label: { Label("Löschen", systemImage: "trash") }
                                }
                            }
                    }
                } header: {
                    // Abschnittstitel als klare zweite Ebene unter dem großen Titel.
                    Text(g.titel)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .textCase(nil)
                        .padding(.leading, -4)
                }
            }
        }
        .listStyle(.insetGrouped)
        .modifier(Untertitel(text: untertitel))
        .refreshable { await abrufen() }
        .navigationTitle("Hausaufgaben")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { neu = true } label: { Label("Eigene Hausaufgabe", systemImage: "plus.circle") }
            }
        }
        .fullScreenCover(isPresented: $loslegen) { LoslegenView() }
        .sheet(item: $bearbeiten) { h in EigeneHABearbeiten(ha: h, istNeu: false) }
        .sheet(isPresented: $neu) {
            EigeneHABearbeiten(ha: EigeneHausaufgabe(fach: "Deutsch", text: "",
                                                     faellig: Schuljahr.naechsterSchultag(nach: Date())), istNeu: true)
        }
    }

    private var untertitel: String {
        let offen = heft.hausaufgaben.filter { !$0.erledigt && $0.faellig >= Tag.start(Date()) }
        guard let n = offen.map(\.faellig).min() else { return "nichts offen" }
        return "\(offen.count) offen · nächste \(Tag.relativ(n))"
    }
}

/// Eine Hausaufgabe mit Haken, Fach, Text und Hinweis.
struct HAZeileView: View {
    @EnvironmentObject private var heft: Heft
    let z: HAZeile
    var mitDatum = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Haken(an: z.erledigt) { withAnimation { heft.umschalten(z) } }
            FachMarke(fach: z.fach).padding(.top, 8)
            VStack(alignment: .leading, spacing: 3) {
                Text(z.text)
                    .strikethrough(z.erledigt)
                    .foregroundStyle(z.erledigt ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                if !z.hinweis.isEmpty {
                    Text(z.hinweis).font(.callout).foregroundStyle(.secondary)
                }
                HStack(spacing: 6) {
                    Text(z.fach)
                    if mitDatum { Text("· \(Tag.kurz(z.faellig))") }
                    if z.eigen { Text("· eigene") }
                    else if !z.lehrkraft.isEmpty { Text("· \(z.lehrkraft)") }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 10)
            Spacer(minLength: 0)
            VorlesenKnopf(text: z.vorleseText)
        }
        .padding(.trailing, 12)
        .padding(.leading, 4)
    }
}

/// Eigene Hausaufgabe eintragen oder ändern.
struct EigeneHABearbeiten: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.dismiss) private var dismiss
    @State var ha: EigeneHausaufgabe
    let istNeu: Bool

    var body: some View {
        NavigationStack {
            Form {
                FachWahl(fach: $ha.fach)
                Section("Was ist zu tun?") {
                    TextField("z. B. Buch S. 42 Nr. 3", text: $ha.text, axis: .vertical)
                        .lineLimit(2...6)
                }
                DatePicker("Fällig am", selection: $ha.faellig, displayedComponents: .date)
                    .environment(\.locale, Locale(identifier: "de_DE"))
                if !istNeu {
                    Section {
                        Button("Löschen", role: .destructive) { heft.loescheHA(ha.id); dismiss() }
                    }
                }
            }
            .navigationTitle(istNeu ? "Eigene Hausaufgabe" : "Hausaufgabe ändern")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        ha.text = ha.text.trimmingCharacters(in: .whitespacesAndNewlines)
                        heft.speichere(ha)
                        dismiss()
                    }
                    .disabled(ha.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Graue Kontextzeile unter dem großen Titel (ab iOS 26), sonst nichts.
struct Untertitel: ViewModifier {
    let text: String
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.navigationSubtitle(text)
        } else {
            content
        }
    }
}
