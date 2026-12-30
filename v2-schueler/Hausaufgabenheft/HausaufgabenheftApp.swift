import SwiftUI

@main
struct HausaufgabenheftApp: App {
    @StateObject private var heft = Heft()
    @StateObject private var drive = DriveZugang()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            HauptView()
                .environmentObject(heft)
                .environmentObject(drive)
        }
        .onChange(of: phase) { _, neu in
            if neu == .active { NotificationCenter.default.post(name: .abrufen, object: nil) }
        }
    }
}

extension Notification.Name {
    static let abrufen = Notification.Name("hausaufgabenheft.abrufen")
}

struct HauptView: View {
    enum Reiter: String { case heute, hausaufgaben, stundenplan, proben, todo, tasche, mehr }

    @EnvironmentObject private var heft: Heft
    @EnvironmentObject private var drive: DriveZugang
    @State private var pfad: [Reiter] = []
    @State private var meldung: String?
    @State private var letzterVersuch = Date.distantPast
    /// Anmeldung abgebrochen: das Fenster nicht von selbst wieder öffnen (erst über Einstellungen).
    @State private var anmeldungAbgebrochen = false

    @Environment(\.horizontalSizeClass) private var sizeClass
    /// iPad: gewählter Bereich in der blauen Leiste.
    @State private var bereich: Reiter = .heute
    @AppStorage(HeftStil.schluessel) private var stil: HeftStil = .fokus

    var body: some View {
        Group {
            if sizeClass == .regular {
                // iPad: blaue Leiste links (Design „Fokus“), Inhalt rechts.
                HStack(spacing: 0) {
                    HeftLeiste(bereich: $bereich)
                    NavigationStack { ansicht(bereich) }
                        .id(bereich)
                }
                .heftHintergrund()
                .environment(\.oeffnen) { bereich = $0 }
            } else {
                telefon
            }
        }
        .mitHeftStil(stil)
        .mitStartBild()
        .overlay(alignment: .top) {
            if let meldung {
                Text(meldung)
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $drive.anmeldungZeigen, onDismiss: {
            if drive.zustand == .angemeldet { Task { await abrufen(still: true) } } else { anmeldungAbgebrochen = true }
        }) {
            AnmeldungView()
        }
        .task {
            await abrufen(still: true)
            // Alle 5 Minuten nachsehen, solange die App offen ist.
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 300_000_000_000)
                await abrufen(still: true)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .abrufen)) { _ in
            guard Date().timeIntervalSince(letzterVersuch) > 60 else { return }
            Task { await abrufen(still: true) }
        }
        .environment(\.abrufen) { await abrufen(still: false) }
    }

    /// iPhone: Übersicht mit großen Kacheln, jede öffnet ihren Bereich.
    private var telefon: some View {
        NavigationStack(path: $pfad) {
            HeuteView()
                .navigationDestination(for: Reiter.self) { ansicht($0) }
        }
        .environment(\.oeffnen) { r in if pfad.last != r { pfad = r == .heute ? [] : [r] } }
    }

    private func ansicht(_ r: Reiter) -> some View {
        ansichtInhalt(r)
            .scrollContentBackground(HeftStil.aktuell == .fokus ? .automatic : .hidden)
            .heftHintergrund()
    }

    @ViewBuilder private func ansichtInhalt(_ r: Reiter) -> some View {
        switch r {
        case .hausaufgaben: HausaufgabenView()
        case .stundenplan: StundenplanView()
        case .proben: ProbenView()
        case .todo: ToDoView()
        case .tasche: TascheView()
        case .mehr: MehrView()
        case .heute: HeuteView()
        }
    }

    /// Holt die Dateien der Lehrkräfte. `still`: keine Meldung, wenn sich nichts geändert hat.
    func abrufen(still: Bool) async {
        guard !drive.laedt else { return }
        letzterVersuch = Date()
        do {
            let e = try await drive.abrufen()
            let neu = heft.neueHA(in: e.feeds)
            heft.uebernehmen(e.feeds, klasse: e.klasse)
            if neu > 0 { zeige("\(neu) neue \(neu == 1 ? "Hausaufgabe" : "Hausaufgaben")") }
            else if !still { zeige("Alles aktuell") }
        } catch DriveZugang.AbrufFehler.nichtAngemeldet {
            // Beim ersten Start oder wenn die Anmeldung abgelaufen ist: Anmeldefenster öffnen.
            if !still || (heft.daten.letzterAbruf == nil && !anmeldungAbgebrochen) { drive.anmeldungZeigen = true }
        } catch {
            if !still { zeige(error.localizedDescription) }
        }
    }

    private func zeige(_ text: String) {
        withAnimation { meldung = text }
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            withAnimation { if meldung == text { meldung = nil } }
        }
    }
}

/// Bereich aus einer Kachel der Übersicht öffnen.
struct OeffnenKey: EnvironmentKey {
    static let defaultValue: (HauptView.Reiter) -> Void = { _ in }
}

extension EnvironmentValues {
    var oeffnen: (HauptView.Reiter) -> Void {
        get { self[OeffnenKey.self] }
        set { self[OeffnenKey.self] = newValue }
    }
}

/// „Jetzt abrufen“ aus jeder Ansicht (Ziehen zum Aktualisieren).
struct AbrufenKey: EnvironmentKey {
    static let defaultValue: () async -> Void = {}
}

extension EnvironmentValues {
    var abrufen: () async -> Void {
        get { self[AbrufenKey.self] }
        set { self[AbrufenKey.self] = newValue }
    }
}

/// Karte wie in der Lehrer-App: abgerundet, leicht abgesetzt.
struct Karte<Inhalt: View>: View {
    var titel: String? = nil
    var symbol: String? = nil
    @ViewBuilder var inhalt: Inhalt

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let titel {
                Label(HeftStil.aktuell.titelGross ? titel.uppercased() : titel, systemImage: symbol ?? "circle")
                    .font(HeftStil.aktuell == .fokus ? .subheadline.weight(.semibold) : HeftStil.aktuell.kachelTitel)
                    .foregroundStyle(.secondary)
                    .labelStyle(.titleAndIcon)
            }
            inhalt
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .kachelHintergrund(16)
    }
}

/// Farbiges Fach-Kürzel.
struct FachMarke: View {
    let fach: String
    var body: some View {
        Text(Faecher.kurz(fach))
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: 40, height: 28)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Faecher.farbe(fach)))
            .accessibilityLabel(fach)
    }
}

/// Runder Haken zum Abhaken, groß genug für Finger.
struct Haken: View {
    let an: Bool
    let aktion: () -> Void
    var body: some View {
        Button(action: aktion) {
            Image(systemName: an ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(an ? Color.accentColor : Color.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(an ? "Erledigt" : "Offen")
    }
}

/// Fach als Dropdown (Projektvorgabe: Auswahlmenüs immer als Dropdown).
struct FachWahl: View {
    @Binding var fach: String
    var body: some View {
        Picker("Fach", selection: $fach) {
            ForEach(Faecher.alle, id: \.self) { Text($0).tag($0) }
        }
        .pickerStyle(.menu)
    }
}

/// iPad: schmale Leiste in Dunkelblau mit den Bereichen des Hefts.
struct HeftLeiste: View {
    @Binding var bereich: HauptView.Reiter
    @EnvironmentObject private var heft: Heft

    private let eintraege: [(HauptView.Reiter, String, String)] = [
        (.heute, "Heute", "sun.max"),
        (.hausaufgaben, "Aufgaben", "pencil.and.list.clipboard"),
        (.stundenplan, "Woche", "calendar"),
        (.proben, "Proben", "doc.text.magnifyingglass"),
        (.todo, "To-do", "checkmark.square"),
        (.tasche, "Tasche", "backpack"),
    ]

    var body: some View {
        VStack(spacing: 6) {
            AppSymbol(groesse: 44).padding(.top, 14).padding(.bottom, 10)
            ForEach(eintraege, id: \.0) { e in knopf(e.0, e.1, e.2) }
            Spacer(minLength: 12)
            knopf(.mehr, "Einstellungen", "gearshape")
                .padding(.bottom, 12)
        }
        .frame(width: 92)
        .frame(maxHeight: .infinity)
        // Oben nicht unter die Statuszeile ziehen, sonst sind Uhrzeit und Datum kaum lesbar (wie im Lehrerpult).
        .background(HeftStil.aktuell.leiste, ignoresSafeAreaEdges: [.bottom, .leading])
    }

    private func knopf(_ r: HauptView.Reiter, _ name: String, _ symbol: String) -> some View {
        let an = bereich == r
        return Button { bereich = r } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 20, weight: an ? .semibold : .regular)).frame(height: 24)
                Text(name).font(.system(size: 11, weight: an ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(an ? HeftStil.aktuell.leisteAktiv : Palette.symbolWeiss.opacity(0.85))
            .frame(width: 76, height: 60)
            .background(an ? Palette.symbolWeiss : .clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}
