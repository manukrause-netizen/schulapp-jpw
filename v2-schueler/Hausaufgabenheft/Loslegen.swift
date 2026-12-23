import AVFoundation
import AudioToolbox
import SwiftUI

// „Loslegen“ (Version 2): immer nur eine Hausaufgabe auf dem Bildschirm, mit Vorlesen und Wecker.

// MARK: - Vorlesen

/// Liest Aufgaben mit der Stimme des Geräts vor. Es wird nichts ins Internet geschickt.
@MainActor
final class Vorleser: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = Vorleser()
    /// Text, der gerade vorgelesen wird.
    @Published private(set) var liest: String?
    private let stimme = AVSpeechSynthesizer()

    override init() {
        super.init()
        stimme.delegate = self
    }

    /// Vorlesen oder, wenn genau dieser Text gerade läuft, aufhören.
    func umschalten(_ text: String) {
        let aufhoeren = liest == text
        stopp()
        guard !aufhoeren else { return }
        // Auch bei stumm geschaltetem iPad hörbar.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        let u = AVSpeechUtterance(string: Self.lesbar(text))
        u.voice = AVSpeechSynthesisVoice(language: "de-DE")
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        liest = text
        stimme.speak(u)
    }

    func stopp() {
        liest = nil
        if stimme.isSpeaking { stimme.stopSpeaking(at: .immediate) }
    }

    /// Übliche Kürzel ausschreiben, damit sie richtig klingen.
    static func lesbar(_ text: String) -> String {
        var t = text
        for (kurz, lang) in [("\\bS\\.\\s?(?=\\d)", "Seite "), ("\\bNr\\.\\s?", "Nummer "), ("\\bAB\\b", "Arbeitsblatt"),
                             ("\\bAH\\b", "Arbeitsheft"), ("\\bz\\.\\s?B\\.", "zum Beispiel"), ("(?<=\\d)\\s?[–-]\\s?(?=\\d)", " bis ")] {
            t = t.replacingOccurrences(of: kurz, with: lang, options: .regularExpression)
        }
        return t
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard !self.stimme.isSpeaking else { return }
            self.liest = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

/// Lautsprecher-Knopf zum Vorlesen.
struct VorlesenKnopf: View {
    let text: String
    @ObservedObject private var vorleser = Vorleser.shared

    var body: some View {
        let an = vorleser.liest == text
        Button { vorleser.umschalten(text) } label: {
            Image(systemName: an ? "stop.circle.fill" : "speaker.wave.2")
                .font(.body.weight(.semibold))
                .foregroundStyle(an ? Color.accentColor : Color.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(an ? "Vorlesen beenden" : "Vorlesen")
    }
}

extension HAZeile {
    var vorleseText: String { [fach, text, hinweis].filter { !$0.isEmpty }.joined(separator: ". ") }
}

// MARK: - Loslegen

struct LoslegenView: View {
    @EnvironmentObject private var heft: Heft
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var vorleser = Vorleser.shared
    /// Reihenfolge beim Start; „Andere zuerst“ stellt die erste nach hinten.
    @State private var reihe: [String] = []
    @State private var gesamt = 0
    @State private var ende: Date?
    @State private var pause = false
    @State private var abgelaufen = false

    private var offen: [HAZeile] {
        let alle = Dictionary(heft.hausaufgaben.filter { !$0.erledigt }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return reihe.compactMap { alle[$0] }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(offen.isEmpty ? "" : "\(gesamt - offen.count + 1) von \(gesamt)").font(.headline).foregroundStyle(.secondary)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.title3.weight(.semibold)).frame(width: 48, height: 48)
                        .background(Circle().fill(HeftStil.aktuell.kachel)).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Schließen")
            }
            ScrollView {
                VStack(spacing: 28) {
                    if pause { pausenBild } else if let z = offen.first { aufgabe(z) } else { fertig }
                    if !offen.isEmpty || pause { wecker }
                }
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            }
        }
        .padding(24)
        .heftHintergrund()
        .onAppear {
            guard reihe.isEmpty else { return }
            let bis = Schuljahr.naechsterSchultag(nach: Tag.start(Date()))
            let dringend = heft.offeneHA.filter { $0.faellig <= bis }
            reihe = (dringend.isEmpty ? heft.offeneHA : dringend).map(\.id)
            gesamt = reihe.count
        }
        .onDisappear { vorleser.stopp() }
        // Der Wecker läuft nur, solange „Loslegen“ offen ist.
        .task(id: ende) {
            guard let ende else { return }
            try? await Task.sleep(nanoseconds: UInt64(max(0, ende.timeIntervalSinceNow) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            AudioServicesPlayAlertSound(1005)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation { abgelaufen = true; pause = false; self.ende = nil }
        }
    }

    private func aufgabe(_ z: HAZeile) -> some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    FachMarke(fach: z.fach)
                    Text(z.fach).font(.headline)
                    Spacer(minLength: 0)
                    VorlesenKnopf(text: z.vorleseText)
                }
                Text(z.text).font(.system(size: 30, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                if !z.hinweis.isEmpty { Text(z.hinweis).font(.title3).foregroundStyle(.secondary) }
                Text("bis \(Tag.relativ(z.faellig))").font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .kachelHintergrund(24)
            Button {
                vorleser.stopp()
                withAnimation { heft.umschalten(z) }
            } label: {
                Label("Geschafft", systemImage: "checkmark").font(.title2.weight(.bold)).frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.borderedProminent)
            HStack(spacing: 14) {
                if offen.count > 1 {
                    Button { vorleser.stopp(); withAnimation { reihe.removeAll { $0 == z.id }; reihe.append(z.id) } } label: {
                        Text("Andere zuerst").frame(maxWidth: .infinity, minHeight: 36)
                    }
                }
                Button { vorleser.stopp(); starte(5, pause: true) } label: { Text("5 Minuten Pause").frame(maxWidth: .infinity, minHeight: 36) }
            }
            .buttonStyle(.bordered)
        }
    }

    private var pausenBild: some View {
        VStack(spacing: 14) {
            Image(systemName: "cup.and.saucer.fill").font(.system(size: 60)).foregroundStyle(Color.accentColor)
            Text("Pause").font(.largeTitle.bold())
            Text("Trink etwas und beweg dich.").font(.title3).foregroundStyle(.secondary)
            Button { withAnimation { pause = false; ende = nil } } label: { Text("Weitermachen").frame(minWidth: 200, minHeight: 40) }
                .buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 40)
    }

    private var fertig: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 72)).foregroundStyle(Palette.salbei)
            Text("Alles geschafft!").font(.largeTitle.bold())
            Text("Pack jetzt noch deine Tasche für den nächsten Schultag.").font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button { dismiss() } label: { Text("Fertig").frame(minWidth: 200, minHeight: 40) }.buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 60)
    }

    // MARK: Wecker

    private func starte(_ minuten: Int, pause p: Bool = false) {
        withAnimation { abgelaufen = false; pause = p; ende = Date().addingTimeInterval(Double(minuten) * 60) }
    }

    @ViewBuilder private var wecker: some View {
        if let ende {
            HStack(spacing: 14) {
                Image(systemName: "timer")
                Text(timerInterval: min(Date(), ende)...ende, countsDown: true).monospacedDigit().font(.title2.weight(.semibold))
                Button("Stopp") { withAnimation { self.ende = nil; pause = false } }.buttonStyle(.bordered)
            }
            .frame(minHeight: 48)
        } else {
            VStack(spacing: 10) {
                Text(abgelaufen ? "Die Zeit ist um. Gut gemacht!" : "Wecker stellen").font(.subheadline.weight(.semibold))
                    .foregroundStyle(abgelaufen ? Color.accentColor : Color.secondary)
                HStack(spacing: 10) {
                    ForEach([10, 15, 20], id: \.self) { m in
                        Button { starte(m) } label: { Text("\(m) Min").frame(minWidth: 70, minHeight: 36) }.buttonStyle(.bordered)
                    }
                }
            }
        }
    }
}
