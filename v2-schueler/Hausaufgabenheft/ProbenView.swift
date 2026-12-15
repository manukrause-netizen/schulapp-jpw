import SwiftUI

struct ProbenView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.abrufen) private var abrufen
    @State private var bearbeiten: EigeneProbe?
    @State private var neu = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if heft.kommendeProben.isEmpty {
                    ContentUnavailableView("Keine Proben angekündigt", systemImage: "doc.text",
                                           description: Text("Probentermine deiner Klasse erscheinen hier automatisch. Eigene trägst du mit + ein."))
                        .padding(.top, 40)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                    ForEach(heft.kommendeProben) { p in kachel(p) }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .refreshable { await abrufen() }
        .navigationTitle("Proben")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { neu = true } label: { Label("Eigener Probentermin", systemImage: "plus") }
            }
        }
        .sheet(item: $bearbeiten) { p in EigeneProbeBearbeiten(probe: p, istNeu: false) }
        .sheet(isPresented: $neu) {
            EigeneProbeBearbeiten(probe: EigeneProbe(fach: "Mathematik", thema: "",
                                                     datum: Schuljahr.naechsterSchultag(nach: Date())), istNeu: true)
        }
    }

    private func kachel(_ p: ProbenZeile) -> some View {
        let n = Tag.tage(bis: p.datum)
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Text(p.datum.formatted(.dateTime.day())).font(.title2.bold())
                Text(p.datum.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "de_DE")))).font(.caption)
            }
            .foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Faecher.farbe(p.fach)))
            VStack(alignment: .leading, spacing: 3) {
                Text(p.fach).font(.headline)
                if !p.thema.isEmpty { Text(p.thema).fixedSize(horizontal: false, vertical: true) }
                if !p.hinweis.isEmpty { Text(p.hinweis).font(.callout).foregroundStyle(.secondary) }
                Text(n == 0 ? "heute" : n == 1 ? "morgen" : "in \(n) Tagen · \(Tag.kurz(p.datum))")
                    .font(.caption.weight(n <= 3 ? .semibold : .regular))
                    .foregroundStyle(n <= 3 ? Palette.ocker : Color.secondary)
                if p.eigen { Text("eigener Eintrag").font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .contentShape(Rectangle())
        .onTapGesture { if let e = heft.eigeneProbe(p) { bearbeiten = e } }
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
