import SwiftUI

struct HausaufgabenView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.abrufen) private var abrufen
    @State private var erledigteZeigen = false
    @State private var bearbeiten: EigeneHausaufgabe?
    @State private var neu = false

    private var liste: [HAZeile] {
        let heute = Tag.start(Date())
        return erledigteZeigen
            ? Array(heft.hausaufgaben.filter(\.erledigt).reversed())
            : heft.hausaufgaben.filter { !$0.erledigt && $0.faellig >= heute }
    }

    private var gruppen: [(tag: Date, eintraege: [HAZeile])] {
        let g = Dictionary(grouping: liste) { $0.faellig }.map { ($0.key, $0.value) }
        return erledigteZeigen ? g.sorted { $0.0 > $1.0 } : g.sorted { $0.0 < $1.0 }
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

            if liste.isEmpty {
                ContentUnavailableView(erledigteZeigen ? "Noch nichts erledigt" : "Keine Hausaufgaben",
                                       systemImage: "book",
                                       description: Text(erledigteZeigen ? "Abgehakte Hausaufgaben erscheinen hier."
                                                         : "Deine Lehrkräfte tragen Hausaufgaben ein. Eigene trägst du mit + ein."))
                    .listRowBackground(Color.clear)
            }
            ForEach(gruppen, id: \.tag) { g in
                Section(ueberschrift(g.tag)) {
                    ForEach(g.eintraege) { z in
                        HAZeileView(z: z)
                            .listRowInsets(EdgeInsets())
                            .contentShape(Rectangle())
                            .onTapGesture { if let h = heft.eigeneHA(z) { bearbeiten = h } }
                            .swipeActions {
                                if z.eigen, let h = heft.eigeneHA(z) {
                                    Button(role: .destructive) { heft.loescheHA(h.id) } label: { Label("Löschen", systemImage: "trash") }
                                }
                            }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable { await abrufen() }
        .navigationTitle("Hausaufgaben")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { neu = true } label: { Label("Eigene Hausaufgabe", systemImage: "plus") }
            }
        }
        .sheet(item: $bearbeiten) { h in EigeneHABearbeiten(ha: h, istNeu: false) }
        .sheet(isPresented: $neu) {
            EigeneHABearbeiten(ha: EigeneHausaufgabe(fach: "Deutsch", text: "",
                                                     faellig: Schuljahr.naechsterSchultag(nach: Date())), istNeu: true)
        }
    }

    private func ueberschrift(_ d: Date) -> String {
        let r = Tag.relativ(d)
        return r == Tag.kurz(d) ? "fällig \(Tag.lang(d))" : "fällig \(r), \(Tag.kurz(d))"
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
                if mitDatum {
                    Text("bis \(Tag.relativ(z.faellig))").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                Text(z.text)
                    .strikethrough(z.erledigt)
                    .foregroundStyle(z.erledigt ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                if !z.hinweis.isEmpty {
                    Text(z.hinweis).font(.callout).foregroundStyle(.secondary)
                }
                HStack(spacing: 6) {
                    Text(z.fach)
                    if z.eigen { Text("· eigene") }
                    else if !z.lehrkraft.isEmpty { Text("· \(z.lehrkraft)") }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 10)
            Spacer(minLength: 0)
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
