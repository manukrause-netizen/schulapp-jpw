import SwiftUI

/// Pausenaufsicht der Lehrkraft. Gilt jede Woche an einem Wochentag (`wochentag`)
/// oder nur an einem einzelnen Tag (`datum`, z. B. Vertretungsaufsicht).
struct Aufsicht: SyncRecord {
    var id = UUID()
    /// Beginn der Pause (Minuten seit Mitternacht); verbindet die Aufsicht mit der Pause.
    var pause: Int
    /// 1 = Montag … 5 = Freitag; gesetzt = jede Woche.
    var wochentag: Int?
    /// Gesetzt = nur an diesem Tag.
    var datum: Date?
    /// Ort bzw. Bereich, z. B. „Pausenhof“.
    var ort: String = ""
    var notiz: String? = nil
    /// Tage (ISO-Datum), an denen eine wöchentliche Aufsicht entfällt.
    var entfaellt: [String]? = nil
    var geaendert = Date()
    var geloescht = false

    var jedeWoche: Bool { datum == nil }
    var titel: String { ort.isEmpty ? "Aufsicht" : ort }

    /// Häufige Bereiche als Vorschlag (eigene Orte kommen dazu).
    static let ortVorschlaege = ["Pausenhof", "Aula", "Gang", "Treppenhaus", "Toiletten", "Mensa", "Bushaltestelle", "Sportplatz"]
}

extension SyncStore {
    /// Aufsichten in der Pause mit Beginn `pause` an diesem Tag (wöchentliche und einmalige).
    /// Leer an Wochenenden und in den Ferien.
    func aufsichten(am tag: Date, pause: Int) -> [Aufsicht] {
        aufsichten(am: tag).filter { $0.pause == pause }
    }

    /// Alle Aufsichten eines Tages, nach Pausenbeginn sortiert.
    func aufsichten(am tag: Date) -> [Aufsicht] {
        guard Schuljahr.istSchultag(tag) else { return [] }
        let wd = Tag.wochentag(tag)
        let iso = Tag.iso(tag)
        return doc.aufsichten.aktiv.filter { a in
            if let d = a.datum { return Tag.gleich(d, tag) }
            return a.wochentag == wd && !(a.entfaellt ?? []).contains(iso)
        }
        .sorted { $0.pause < $1.pause }
    }

    /// Wöchentliche Aufsichten an einem Wochentag in einer Pause (für „Stundenplan festlegen“).
    func aufsichten(wochentag: Int, pause: Int) -> [Aufsicht] {
        doc.aufsichten.aktiv.filter { $0.datum == nil && $0.wochentag == wochentag && $0.pause == pause }
    }

    /// Wöchentliche Aufsicht, die an diesem Tag ausgesetzt ist (zum Wiederherstellen).
    func entfalleneAufsichten(am tag: Date, pause: Int) -> [Aufsicht] {
        let iso = Tag.iso(tag)
        return doc.aufsichten.aktiv.filter {
            $0.datum == nil && $0.wochentag == Tag.wochentag(tag) && $0.pause == pause && ($0.entfaellt ?? []).contains(iso)
        }
    }

    /// Bisher verwendete Orte und die Standardvorschläge.
    var aufsichtsOrte: [String] {
        var orte: [String] = []
        for o in doc.aufsichten.aktiv.map(\.ort) + Aufsicht.ortVorschlaege where !o.isEmpty && !orte.contains(o) {
            orte.append(o)
        }
        return orte
    }

    /// Ändern sich die Pausenzeiten, wandern die Aufsichten mit (Zuordnung nach Reihenfolge der Pausen).
    func aufsichtenVerschieben(von alt: [Pause], nach neu: [Pause]) {
        let a = alt.sorted { $0.beginn < $1.beginn }.map(\.beginn)
        let n = neu.sorted { $0.beginn < $1.beginn }.map(\.beginn)
        guard a.count == n.count, a != n else { return }
        let zuordnung = Dictionary(uniqueKeysWithValues: zip(a, n))
        let jetzt = Date()
        aendern { d in
            for i in d.aufsichten.indices where !d.aufsichten[i].geloescht {
                if let ziel = zuordnung[d.aufsichten[i].pause], ziel != d.aufsichten[i].pause {
                    d.aufsichten[i].pause = ziel
                    d.aufsichten[i].geaendert = jetzt
                }
            }
        }
    }
}

/// Angetippte Pause: an einem bestimmten Tag (Modul Unterricht) oder nur am Wochentag (Stundenplan festlegen).
struct PausenAuswahl: Identifiable {
    let pause: Pause
    let wochentag: Int
    /// nil = fester Stundenplan (nur wöchentliche Aufsichten).
    let datum: Date?
    var id: String { "\(datum.map(Tag.iso) ?? "wd\(wochentag)")-\(pause.beginn)" }
}

/// Zelle für eine Pause in der Wochen- bzw. Stundenplanansicht.
struct PausenZelle: View {
    let aufsichten: [Aufsicht]
    var aktiv = true
    let tippen: () -> Void

    var body: some View {
        Button(action: tippen) {
            HStack(spacing: 4) {
                if aufsichten.isEmpty {
                    Image(systemName: "plus").font(.caption2).foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                } else {
                    Image(systemName: "eye.fill").font(.caption2)
                    Text(aufsichten.map(\.titel).joined(separator: ", "))
                        .font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
            }
            .foregroundStyle(aufsichten.isEmpty ? Color.secondary : Palette.kupfer)
            .padding(.horizontal, 8)
            .frame(minWidth: 90, maxWidth: .infinity, minHeight: 30)
            .background(RoundedRectangle(cornerRadius: 6)
                .fill(aufsichten.isEmpty ? Color.secondary.opacity(0.08) : Palette.kupfer.opacity(0.16)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!aktiv)
        .accessibilityLabel(aufsichten.isEmpty ? "Aufsicht eintragen" : "Aufsicht: " + aufsichten.map(\.titel).joined(separator: ", "))
    }
}

/// Aufsicht in einer Pause eintragen oder ändern.
struct AufsichtBearbeiten: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let auswahl: PausenAuswahl
    @State private var a: Aufsicht
    @State private var istNeu: Bool
    @State private var jedeWoche: Bool

    init(auswahl: PausenAuswahl, vorhanden: Aufsicht?) {
        self.auswahl = auswahl
        let neu = Aufsicht(pause: auswahl.pause.beginn, wochentag: auswahl.wochentag)
        _a = State(initialValue: vorhanden ?? neu)
        _istNeu = State(initialValue: vorhanden == nil)
        _jedeWoche = State(initialValue: vorhanden?.jedeWoche ?? true)
    }

    private var wochentagName: String { Tag.wochentage[auswahl.wochentag - 1] }
    private var zeit: String { "\(Schuljahr.zeit(auswahl.pause.beginn))–\(Schuljahr.zeit(auswahl.pause.ende))" }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent(auswahl.pause.name, value: zeit)
                    HStack {
                        TextField("Ort oder Bereich", text: $a.ort, prompt: Text("z. B. Pausenhof"))
                        Menu {
                            ForEach(store.aufsichtsOrte, id: \.self) { o in Button(o) { a.ort = o } }
                        } label: {
                            Image(systemName: "list.bullet").frame(minWidth: 32, minHeight: 32)
                        }
                        .fixedSize()
                        .accessibilityLabel("Ort auswählen")
                    }
                    if auswahl.datum != nil && istNeu {
                        Picker("Gilt", selection: $jedeWoche) {
                            Text("Jeden \(wochentagName)").tag(true)
                            Text("Nur an diesem Tag").tag(false)
                        }
                        .pickerStyle(.segmented)
                    } else {
                        LabeledContent("Gilt", value: jedeWoche ? "Jeden \(wochentagName)" : "Nur am \(a.datum?.formatted(.dateTime.day().month(.twoDigits).year()) ?? "")")
                    }
                } footer: {
                    Text(jedeWoche ? "Die Aufsicht steht jede Woche in dieser Pause, auch nach den Ferien."
                                   : "Die Aufsicht steht nur an diesem Tag, z. B. als Vertretung.")
                }
                Section("Notiz") {
                    TextField("z. B. mit Kollegin/Kollege, Schlüssel …", text: Binding(get: { a.notiz ?? "" }, set: { a.notiz = $0.isEmpty ? nil : $0 }), axis: .vertical)
                        .lineLimit(2...5)
                        .labelsHidden()
                }
                if !istNeu {
                    Section {
                        if a.jedeWoche, let tag = auswahl.datum {
                            Button("Nur an diesem Tag entfällt", systemImage: "calendar.badge.minus") {
                                var e = a.entfaellt ?? []
                                e.append(Tag.iso(tag))
                                a.entfaellt = e
                                store.speichere(a, in: \.aufsichten)
                                dismiss()
                            }
                        }
                        Button(a.jedeWoche ? "Aufsicht jeden \(wochentagName) löschen" : "Aufsicht löschen", role: .destructive) {
                            store.loesche(a, in: \.aufsichten)
                            dismiss()
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(titel)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { sichern(); dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, idealWidth: 480, minHeight: 400)
        #endif
    }

    private var titel: String {
        if let d = auswahl.datum { return "Aufsicht · \(wochentagName), \(d.formatted(.dateTime.day().month(.twoDigits)))" }
        return "Aufsicht · \(wochentagName)"
    }

    private func sichern() {
        a.ort = a.ort.trimmingCharacters(in: .whitespacesAndNewlines)
        if istNeu {
            if jedeWoche || auswahl.datum == nil {
                a.wochentag = auswahl.wochentag
                a.datum = nil
            } else {
                a.wochentag = nil
                a.datum = auswahl.datum.map(Tag.start)
            }
        }
        store.speichere(a, in: \.aufsichten)
    }
}

/// Liste der Aufsichten einer Pause, wenn mehrere eingetragen sind, sonst gleich das Bearbeiten-Blatt.
struct AufsichtenBlatt: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.dismiss) private var dismiss
    let auswahl: PausenAuswahl
    @State private var gewaehlt: Aufsicht?
    @State private var neu = false

    private var liste: [Aufsicht] {
        if let d = auswahl.datum { return store.aufsichten(am: d, pause: auswahl.pause.beginn) }
        return store.aufsichten(wochentag: auswahl.wochentag, pause: auswahl.pause.beginn)
    }
    private var entfallen: [Aufsicht] {
        auswahl.datum.map { store.entfalleneAufsichten(am: $0, pause: auswahl.pause.beginn) } ?? []
    }

    var body: some View {
        if liste.count <= 1 && entfallen.isEmpty {
            AufsichtBearbeiten(auswahl: auswahl, vorhanden: liste.first)
        } else {
            NavigationStack {
                List {
                    Section {
                        ForEach(liste) { x in
                            Button { gewaehlt = x } label: {
                                LabeledContent(x.titel, value: x.jedeWoche ? "jede Woche" : "nur heute")
                            }
                        }
                        Button("Weitere Aufsicht eintragen", systemImage: "plus.circle") { neu = true }
                    }
                    if !entfallen.isEmpty, let tag = auswahl.datum {
                        Section("An diesem Tag entfallen") {
                            ForEach(entfallen) { x in
                                Button("\(x.titel) wieder eintragen", systemImage: "arrow.uturn.backward") {
                                    var y = x
                                    y.entfaellt = (y.entfaellt ?? []).filter { $0 != Tag.iso(tag) }
                                    if y.entfaellt?.isEmpty == true { y.entfaellt = nil }
                                    store.speichere(y, in: \.aufsichten)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("\(auswahl.pause.name) \(Schuljahr.zeit(auswahl.pause.beginn))")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
                }
                .sheet(item: $gewaehlt) { x in AufsichtBearbeiten(auswahl: auswahl, vorhanden: x) }
                .sheet(isPresented: $neu) { AufsichtBearbeiten(auswahl: auswahl, vorhanden: nil) }
            }
            #if os(macOS)
            .frame(minWidth: 420, minHeight: 320)
            #endif
        }
    }
}

/// Linke Spalte einer Pausenzeile: Name und Uhrzeit.
struct PausenKopf: View {
    let pause: Pause
    var body: some View {
        VStack(spacing: 0) {
            Text(pause.name).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            Text(Schuljahr.zeit(pause.beginn)).font(.caption2).foregroundStyle(.secondary)
        }
        .foregroundStyle(.secondary)
        .frame(width: 64)
    }
}
