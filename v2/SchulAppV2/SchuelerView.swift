import SwiftUI

/// Angaben zu einer Schülerin oder einem Schüler. Liegt nur verschlüsselt in der eigenen Sync-Datei.
struct SchuelerBearbeiten: View {
    @Environment(\.dismiss) private var dismiss
    @State var s: Schueler
    let fertig: (Schueler) -> Void

    private func text(_ k: WritableKeyPath<Schueler, String?>) -> Binding<String> {
        Binding(get: { s[keyPath: k] ?? "" },
                set: { s[keyPath: k] = $0.isEmpty ? nil : $0 })
    }
    private func an(_ k: WritableKeyPath<Schueler, Bool?>) -> Binding<Bool> {
        Binding(get: { s[keyPath: k] ?? false }, set: { s[keyPath: k] = $0 ? true : nil })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Vorname", text: $s.vorname)
                    TextField("Nachname", text: $s.nachname)
                    Picker("Geschlecht", selection: $s.geschlecht) {
                        Text("Keine Angabe").tag(Schueler.Geschlecht?.none)
                        ForEach(Schueler.Geschlecht.allCases, id: \.self) { Text($0.rawValue).tag(Schueler.Geschlecht?.some($0)) }
                    }
                    .pickerStyle(.menu)
                    Toggle("Geburtsdatum angeben", isOn: Binding(
                        get: { s.geburtsdatum != nil },
                        set: { s.geburtsdatum = $0 ? (s.geburtsdatum ?? Tag.plus(Date(), -12 * 365)) : nil }))
                    if s.geburtsdatum != nil {
                        DatePicker("Geburtsdatum", selection: Binding(get: { s.geburtsdatum ?? Date() }, set: { s.geburtsdatum = Tag.start($0) }),
                                   in: ...Date(), displayedComponents: .date)
                    }
                }
                Section("Kontakt") {
                    telefon("Telefon 1", \.telefon1)
                    telefon("Telefon 2", \.telefon2)
                }
                Section("Adresse") {
                    HStack {
                        TextField("Straße", text: text(\.strasse))
                        TextField("Nr.", text: text(\.hausnummer)).frame(maxWidth: 70)
                    }
                    HStack {
                        TextField("PLZ", text: text(\.plz)).frame(maxWidth: 80)
                            #if os(iOS)
                            .keyboardType(.numberPad)
                            #endif
                        TextField("Ort", text: text(\.ort))
                    }
                }
                Section("Medikamente") {
                    TextField("z. B. Notfallmedikament, Allergie", text: text(\.medikamente), axis: .vertical)
                        .lineLimit(2...5).labelsHidden()
                }
                Section("Besonderheiten") {
                    Picker("LRS / RS / LS", selection: Binding(get: { s.teilleistung ?? .keine },
                                                              set: { s.teilleistung = $0 == .keine ? nil : $0
                                                                     if $0 == .keine { s.notenaussetzung = nil } })) {
                        ForEach(Schueler.Teilleistung.allCases, id: \.self) { Text($0.langname).tag($0) }
                    }
                    .pickerStyle(.menu)
                    if let tl = s.teilleistung, tl != .keine {
                        Toggle("Notenaussetzung", isOn: an(\.notenaussetzung))
                        if s.notenaussetzung == true {
                            Label("Förderplan nicht vergessen!", systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange).fontWeight(.semibold)
                        }
                    }
                    Toggle("Dyskalkulie", isOn: an(\.dyskalkulie))
                    Toggle("Sonderpädagogischer Förderbedarf", isOn: an(\.foerderbedarf))
                    if s.foerderbedarf == true {
                        ForEach(Schueler.foerderBereiche, id: \.self) { b in
                            Toggle(b, isOn: Binding(
                                get: { s.foerderbereiche?.contains(b) ?? false },
                                set: { ein in
                                    var l = s.foerderbereiche ?? []
                                    if ein { l.append(b) } else { l.removeAll { $0 == b } }
                                    s.foerderbereiche = l.isEmpty ? nil : l
                                }))
                            .padding(.leading, 16)
                        }
                    }
                }
                Section("Sonstiges") {
                    TextField("Freie Notizen", text: text(\.sonstiges), axis: .vertical)
                        .lineLimit(3...8).labelsHidden()
                }
                Section {
                    Text("Diese Angaben liegen nur verschlüsselt in deiner Sync-Datei. Gesundheitsdaten und Förderbedarf sind besonders geschützte Daten: Trage nur ein, was du für den Unterricht wirklich brauchst.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(s.vorname.isEmpty && s.nachname.isEmpty ? "Schüler" : "\(s.vorname) \(s.nachname)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        s.vorname = s.vorname.trimmingCharacters(in: .whitespaces)
                        s.nachname = s.nachname.trimmingCharacters(in: .whitespaces)
                        fertig(s)
                        dismiss()
                    }
                    .disabled(s.vorname.trimmingCharacters(in: .whitespaces).isEmpty && s.nachname.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 520, minHeight: 640, idealHeight: 760)
        #endif
    }

    private func telefon(_ titel: String, _ k: WritableKeyPath<Schueler, String?>) -> some View {
        TextField(titel, text: text(k))
            #if os(iOS)
            .keyboardType(.phonePad)
            .textContentType(.telephoneNumber)
            #endif
    }
}
