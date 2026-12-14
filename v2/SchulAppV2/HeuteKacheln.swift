import SwiftUI

// Kacheln der Startseite „Heute“, die mehr als eine Liste sind.

/// Schnell eine Beobachtung zu einem Schüler eintragen. Der Eintrag landet im Modul Schüler
/// (Beobachtungen bzw. Notizen). Läuft gerade eine Stunde, sind Klasse und Fach vorausgewählt.
struct SchnelleBeobachtungKachel: View {
    @EnvironmentObject private var store: SyncStore
    /// Zuletzt gewählte Klasse (gilt auf diesem Gerät).
    @AppStorage("v2.heuteBeobKlasse") private var gespeicherteKlasse = ""
    /// In dieser Sitzung von Hand gewählte Klasse (hat Vorrang vor der laufenden Stunde).
    @State private var gewaehlteKlasse: UUID?
    @State private var schuelerID: UUID?
    @State private var art: SchuelerEintrag.Art = .arbeitsverhalten
    @State private var text = ""
    @State private var bestaetigung: String?
    @FocusState private var textAktiv: Bool
    let jetzt: Date

    static let arten: [SchuelerEintrag.Art] = [.arbeitsverhalten, .sozialverhalten, .notiz]

    /// Die Stunde, die gerade läuft (nicht ausgefallen).
    private var laufendeStunde: Unterricht? {
        let min = Tag.minutenSeitMitternacht(jetzt)
        return store.unterricht(am: Tag.start(jetzt)).first {
            let z = Schuljahr.stunden[$0.stunde]
            return !$0.ausgefallen && z.beginn <= min && min < z.ende
        }
    }

    private var klasse: Klasse? {
        if let g = gewaehlteKlasse, let k = store.klasse(g), !k.geloescht { return k }
        if let s = laufendeStunde, let k = store.klasse(s.klasse) { return k }
        return store.klassen.first { $0.id.uuidString == gespeicherteKlasse } ?? store.klassen.first
    }

    /// Fach der laufenden Stunde, wenn sie zur gewählten Klasse gehört.
    private var fach: String {
        guard let s = laufendeStunde, let k = klasse, s.alleKlassen.contains(k.id) else { return "" }
        // Mehrere Fächer (z. B. ES / TE): das Fach, das der gewählte Schüler belegt.
        if s.alleFaecher.count > 1, let sid = schuelerID,
           let sch = k.schueler?.first(where: { $0.id == sid }),
           let f = s.alleFaecher.first(where: { sch.belegt($0) }) { return f }
        return s.fach
    }

    private var bereit: Bool {
        schuelerID != nil && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        if store.klassen.isEmpty {
            Text("Lege zuerst unter „Klassen“ eine Klasse mit Schülern an.").foregroundStyle(.secondary)
        } else if let k = klasse {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Picker("Klasse", selection: Binding(get: { k.id }, set: { neu in
                        gewaehlteKlasse = neu
                        gespeicherteKlasse = neu.uuidString
                        schuelerID = nil
                    })) {
                        ForEach(store.klassen) { Text($0.name).tag($0.id) }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()

                    Picker("Schüler", selection: $schuelerID) {
                        Text("Schüler wählen").tag(UUID?.none)
                        ForEach(k.schuelerSortiert) { s in
                            Text("\(s.nachname), \(s.vorname)").tag(UUID?.some(s.id))
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                Picker("Art", selection: $art) {
                    ForEach(Self.arten, id: \.self) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.menu)

                TextField(platzhalter, text: $text, axis: .vertical)
                    .lineLimit(2...4)
                    .textFieldStyle(.roundedBorder)
                    .focused($textAktiv)

                HStack {
                    if let bestaetigung {
                        Label(bestaetigung, systemImage: "checkmark.circle.fill")
                            .font(.callout).foregroundStyle(.green).lineLimit(1)
                    } else if !fach.isEmpty {
                        Text("Fach: \(fach)").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Eintragen", systemImage: "plus") { eintragen(in: k) }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(!bereit)
                }
            }
        }
    }

    private var platzhalter: String {
        switch art {
        case .sozialverhalten: return "z. B. hilfsbereit, Konflikt in der Pause …"
        case .notiz: return "Notiz"
        default: return "z. B. arbeitet konzentriert, braucht viele Hilfen …"
        }
    }

    private func eintragen(in k: Klasse) {
        guard let sid = schuelerID, let s = k.schueler?.first(where: { $0.id == sid }) else { return }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        store.speichere(SchuelerEintrag(klasse: k.id, schueler: sid, art: art, datum: Tag.start(Date()), fach: fach, text: t),
                        in: \.schuelerEintraege)
        text = ""
        schuelerID = nil
        textAktiv = false
        let meldung = "Eingetragen bei \(s.vorname)"
        withAnimation { bestaetigung = meldung }
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if bestaetigung == meldung { withAnimation { bestaetigung = nil } }
        }
    }
}

/// Hausaufgaben, die heute fällig sind (mit Stand der Kontrolle), und die bis zum nächsten Schultag.
struct HausaufgabenHeuteKachel: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.modulOeffnen) private var modulOeffnen
    @AppStorage("v2.haKlasse") private var haKlasse = ""
    let heute: Date

    var body: some View {
        let morgen = Schuljahr.naechsterSchultag(nach: heute)
        let aktiv = store.doc.hausaufgaben.aktiv
        let heuteFaellig = aktiv.filter { Tag.gleich($0.faellig, heute) }.sorted(by: sortierung)
        let spaeter = aktiv.filter { $0.faellig > heute && $0.faellig <= morgen }.sorted(by: sortierung)
        VStack(alignment: .leading, spacing: 8) {
            if heuteFaellig.isEmpty && spaeter.isEmpty {
                Text("Heute und \(Tag.relativ(morgen)) ist nichts fällig.").foregroundStyle(.secondary)
            }
            if !heuteFaellig.isEmpty {
                Text("Heute fällig").font(.subheadline.bold())
                ForEach(heuteFaellig) { zeile($0, mitStand: true) }
            }
            if !spaeter.isEmpty {
                Text("Fällig \(Tag.relativ(morgen))").font(.subheadline.bold()).padding(.top, heuteFaellig.isEmpty ? 0 : 4)
                ForEach(spaeter) { zeile($0, mitStand: false) }
            }
        }
    }

    private func sortierung(_ a: Hausaufgabe, _ b: Hausaufgabe) -> Bool {
        let ka = store.klassenName(a.klasse), kb = store.klassenName(b.klasse)
        return ka == kb ? a.fach < b.fach : ka.localizedStandardCompare(kb) == .orderedAscending
    }

    private func zeile(_ h: Hausaufgabe, mitStand: Bool) -> some View {
        Button {
            haKlasse = h.klasse.uuidString
            modulOeffnen(.hausaufgaben)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                RoundedRectangle(cornerRadius: 2).fill(FachFarbe.farbe(h.fach)).frame(width: 4, height: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(store.klassenName(h.klasse)) · \(h.fach)").font(.caption).foregroundStyle(.secondary)
                    Text(h.text).lineLimit(2)
                }
                Spacer()
                if mitStand, let k = store.klasse(h.klasse) {
                    let gesamt = k.schueler?.count ?? 0
                    let vorgezeigt = (k.schueler ?? []).filter { h.vorgezeigt?[$0.id.uuidString] == true }.count
                    if gesamt > 0 {
                        Text("\(vorgezeigt)/\(gesamt)")
                            .font(.caption.bold().monospacedDigit())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill((vorgezeigt == gesamt ? Color.green : Color.accentColor).opacity(0.15)))
                            .help("\(vorgezeigt) von \(gesamt) vorgezeigt")
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Kachel für ein Modul ohne eigene Inhaltskachel: Symbol, kurze Info, antippen öffnet das Modul.
struct ModulKachel: View {
    @EnvironmentObject private var store: SyncStore
    @Environment(\.modulOeffnen) private var modulOeffnen
    let modul: RootView.Item
    let heute: Date

    var body: some View {
        Button { modulOeffnen(modul) } label: {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: modul.symbol)
                    .font(.system(size: 40))
                    .foregroundStyle(Color.accentColor)
                Text(modul.rawValue).font(.title3.bold())
                if let info { Text(info).foregroundStyle(.secondary).lineLimit(3) }
                Spacer(minLength: 0)
                Label("Öffnen", systemImage: "arrow.right.circle").font(.callout).foregroundStyle(Color.accentColor)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Kurze Info je Modul; neue Module zeigen ohne Eintrag hier nur Symbol und Namen.
    private var info: String? {
        switch modul {
        case .unterricht:
            let n = store.unterricht(am: heute).filter { !$0.ausgefallen }.count
            return n == 0 ? "Heute keine Stunden." : "Heute \(n) Stunde\(n == 1 ? "" : "n")."
        case .schueler:
            let n = store.doc.schuelerEintraege.aktiv.filter { Tag.gleich($0.datum, heute) && $0.art != .hausaufgabe }.count
            return n == 0 ? "Heute noch keine Beobachtungen." : "Heute \(n) Beobachtung\(n == 1 ? "" : "en")."
        case .noten:
            return "Noten eintragen und Notenlisten."
        case .listen:
            let n = store.doc.listen.aktiv.count
            return n == 0 ? "Noch keine Listen." : "\(n) Liste\(n == 1 ? "" : "n")."
        case .belehrungen:
            return "Belehrungen der Klassenleitung."
        case .drive:
            return "Austeilen und Korrigieren."
        case .hausaufgaben:
            return "Hausaufgaben kontrollieren."
        case .proben:
            return "Klassenarbeiten aus dem Schulmanager."
        case .kalender:
            return "Termine und Schulmanager-Kalender."
        default:
            return nil
        }
    }
}
