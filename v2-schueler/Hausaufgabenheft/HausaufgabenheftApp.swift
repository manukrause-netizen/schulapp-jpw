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
    enum Reiter: String { case heute, hausaufgaben, stundenplan, proben, todo, mehr }

    @EnvironmentObject private var heft: Heft
    @EnvironmentObject private var drive: DriveZugang
    @State private var pfad: [Reiter] = []
    @State private var meldung: String?
    @State private var letzterVersuch = Date.distantPast
    /// Anmeldung abgebrochen: das Fenster nicht von selbst wieder öffnen (erst über Einstellungen).
    @State private var anmeldungAbgebrochen = false
    /// Ersteinrichtung abgeschlossen (bei Geräten, die die App schon benutzt haben, setzt Heft das beim Laden).
    @AppStorage(EinrichtungView.fertigKey) private var eingerichtet = false

    var body: some View {
        Group {
            if eingerichtet {
                // Keine Reiterleiste: Die Übersicht besteht aus großen Kacheln, jede öffnet ihren Bereich.
                NavigationStack(path: $pfad) {
                    HeuteView()
                        .navigationDestination(for: Reiter.self) { r in
                            switch r {
                            case .hausaufgaben: HausaufgabenView()
                            case .stundenplan: StundenplanView()
                            case .proben: ProbenView()
                            case .todo: ToDoView()
                            case .mehr: MehrView()
                            case .heute: HeuteView()
                            }
                        }
                }
                .environment(\.oeffnen) { r in if pfad.last != r { pfad = r == .heute ? [] : [r] } }
            } else {
                // Erster Start: Schritt für Schritt durch die Einrichtung (EinrichtungView.swift).
                EinrichtungView { pfad = []; eingerichtet = true }
            }
        }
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
            // Während der Ersteinrichtung meldet sich das Kind im Schritt „Mit ByCS anmelden“ selbst an.
            if eingerichtet && (!still || (heft.daten.letzterAbruf == nil && !anmeldungAbgebrochen)) { drive.anmeldungZeigen = true }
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
                Label(titel, systemImage: symbol ?? "circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .labelStyle(.titleAndIcon)
            }
            inhalt
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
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
