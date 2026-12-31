import SwiftUI

/// Eigene To-do-Liste: schnell eintippen, optional mit Datum, abhaken.
struct ToDoView: View {
    @EnvironmentObject private var heft: Heft
    @State private var neuText = ""
    @State private var erledigteZeigen = false
    @State private var bearbeiten: ToDo?
    /// Gerade abgehakt: bleiben kurz stehen, damit man den Haken sieht (wie in der Lehrer-App).
    @State private var geradeErledigt: Set<UUID> = []
    @FocusState private var fokus: Bool

    private var liste: [ToDo] {
        if erledigteZeigen { return heft.daten.todos.filter(\.erledigt).sorted { $0.erstellt > $1.erstellt } }
        return heft.daten.todos.filter { !$0.erledigt || geradeErledigt.contains($0.id) }.sorted {
            ($0.datum ?? .distantFuture, $0.erstellt) < ($1.datum ?? .distantFuture, $1.erstellt)
        }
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

            if !erledigteZeigen {
                HStack {
                    Image(systemName: "plus.circle.fill").foregroundStyle(Color.accentColor).font(.title2)
                    TextField("Neues To-do", text: $neuText)
                        .focused($fokus)
                        .submitLabel(.done)
                        .onSubmit(hinzufuegen)
                }
                .frame(minHeight: 44)
            }
            if liste.isEmpty {
                ContentUnavailableView(erledigteZeigen ? "Noch nichts erledigt" : "Nichts zu tun",
                                       systemImage: "checkmark.square",
                                       description: Text(erledigteZeigen ? "" : "Schreib oben auf, woran du denken willst, z. B. „Turnbeutel mitnehmen“."))
                    .listRowBackground(Color.clear)
            }
            ForEach(liste) { t in
                HStack(spacing: 8) {
                    Haken(an: t.erledigt) { umschalten(t) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.text).strikethrough(t.erledigt).foregroundStyle(t.erledigt ? .secondary : .primary)
                        if let d = t.datum {
                            Text(Tag.relativ(d)).font(.caption)
                                .foregroundStyle(!t.erledigt && d < Tag.start(Date()) ? Palette.terrakotta : Color.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
                .onTapGesture { bearbeiten = t }
                .swipeActions {
                    Button(role: .destructive) { heft.loescheToDo(t.id) } label: { Label("Löschen", systemImage: "trash") }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("To-do")
        .sheet(item: $bearbeiten) { t in ToDoBearbeiten(todo: t) }
    }

    private func hinzufuegen() {
        let t = neuText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        heft.speichere(ToDo(text: t))
        neuText = ""
        fokus = true
    }

    private func umschalten(_ t: ToDo) {
        var n = t
        n.erledigt.toggle()
        if n.erledigt && !erledigteZeigen {
            geradeErledigt.insert(t.id)
            Task {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                _ = withAnimation { geradeErledigt.remove(t.id) }
            }
        }
        heft.speichere(n)
    }
}

struct ToDoBearbeiten: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.dismiss) private var dismiss
    @State var todo: ToDo

    var body: some View {
        NavigationStack {
            Form {
                TextField("To-do", text: $todo.text, axis: .vertical).lineLimit(1...5)
                Toggle("Mit Datum", isOn: Binding(get: { todo.datum != nil },
                                                  set: { todo.datum = $0 ? (todo.datum ?? Tag.start(Date())) : nil }))
                if todo.datum != nil {
                    DatePicker("Datum", selection: Binding(get: { todo.datum ?? Date() }, set: { todo.datum = Tag.start($0) }),
                               displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "de_DE"))
                }
                Section {
                    Button("Löschen", role: .destructive) { heft.loescheToDo(todo.id); dismiss() }
                }
            }
            .navigationTitle("To-do ändern")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") { heft.speichere(todo); dismiss() }
                        .disabled(todo.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
