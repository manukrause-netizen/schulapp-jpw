import SwiftUI
import LocalAuthentication
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// App-Sperre mit Face ID / Touch ID bzw. Geräte-Code (Datenschutz: Noten, Förderbedarf, Gesundheitsdaten).
///
/// - Beim Start und nach einer einstellbaren Zeit im Hintergrund ist die App gesperrt.
/// - iPad: Ein eigenes Fenster über allem (auch über Blättern, Vorschau und Teilen) verdeckt die Daten.
///   Es erscheint schon, sobald die App inaktiv wird, damit der App-Umschalter keine Daten zeigt.
/// - Mac: Die Fenster der App werden überdeckt; Blätter und Vorschau-Fenster werden ausgeblendet.
///   Bildschirmsperre und Ruhezustand sperren sofort.
/// Die Einstellung gilt nur für dieses Gerät (nicht in der Sync-Datei).
@MainActor
final class AppSperre: ObservableObject {
    static let shared = AppSperre()

    static let schluesselAn = "v2.appSperre"
    static let schluesselMinuten = "v2.appSperreMinuten"
    /// Auswahl für „Sperren nach“: 0 = sofort.
    static let minutenWahl = [0, 1, 5, 15]

    @Published private(set) var gesperrt: Bool
    /// iPad: kurz verdeckt (App inaktiv, z. B. App-Umschalter), ohne gesperrt zu sein.
    @Published private(set) var verdeckt = false
    @Published private(set) var pruefeGerade = false
    @Published private(set) var meldung: String?
    /// Auf dem Gerät ist weder Face ID/Touch ID noch ein Code eingerichtet.
    @Published private(set) var ohneGeraeteCode = false

    private var hintergrundSeit: Date?
    /// Face ID nur einmal je Rückkehr von selbst anbieten (Abbrechen löst sonst gleich die nächste Abfrage aus).
    private var automatischGefragt = false
    private var beobachter: [NSObjectProtocol] = []

    var an: Bool {
        UserDefaults.standard.object(forKey: Self.schluesselAn) as? Bool ?? true
    }
    var minuten: Int {
        UserDefaults.standard.object(forKey: Self.schluesselMinuten) as? Int ?? 1
    }

    private init() {
        gesperrt = UserDefaults.standard.object(forKey: Self.schluesselAn) as? Bool ?? true
        beobachten()
        aktualisieren()
    }

    // MARK: Sperren und Entsperren

    func sperren() {
        guard an else { return }
        gesperrt = true
        meldung = nil
        ExportOrdner.aufraeumen()
        aktualisieren()
    }

    /// Fragt Face ID / Touch ID bzw. den Geräte-Code ab.
    func entsperren() {
        guard gesperrt, !pruefeGerade else { return }
        let ctx = LAContext()
        var fehler: NSError?
        ohneGeraeteCode = false
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &fehler) else {
            let code = fehler.map { LAError.Code(rawValue: $0.code) } ?? nil
            if code == .passcodeNotSet {
                // Nur wenn wirklich kein Code eingerichtet ist, darf man ohne Sperre öffnen.
                ohneGeraeteCode = true
                #if os(iOS)
                meldung = "Auf diesem iPad ist kein Code eingerichtet. Für den Schutz der Schülerdaten bitte unter Einstellungen → Face ID & Code einen Code festlegen."
                #else
                meldung = "Auf diesem Mac ist kein Anmeldepasswort eingerichtet. Bitte in den Systemeinstellungen festlegen."
                #endif
            } else {
                meldung = "Entsperren gerade nicht möglich (\(fehler?.localizedDescription ?? "unbekannter Fehler"), Code \(fehler?.code ?? 0)). Bitte noch einmal versuchen."
            }
            return
        }
        pruefeGerade = true
        meldung = nil
        Task {
            do {
                let ok = try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Lehrerpult entsperren")
                if ok { gesperrt = false }
            } catch let e as LAError where e.code == .userCancel || e.code == .appCancel || e.code == .systemCancel {
                meldung = nil
            } catch {
                meldung = "Entsperren fehlgeschlagen. Bitte noch einmal versuchen."
            }
            pruefeGerade = false
            aktualisieren()
        }
    }

    /// Nur wenn das Gerät keinen Code hat: ohne Sperre öffnen (sonst käme man nicht mehr an die Daten).
    func ohneCodeOeffnen() {
        guard ohneGeraeteCode else { return }
        gesperrt = false
        aktualisieren()
    }

    /// Sperre ein- oder ausschalten. Ausschalten verlangt Face ID / Code.
    func setzeAn(_ neu: Bool) async -> Bool {
        if !neu {
            let ctx = LAContext()
            var fehler: NSError?
            if ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &fehler) {
                guard (try? await ctx.evaluatePolicy(.deviceOwnerAuthentication,
                                                     localizedReason: "App-Sperre ausschalten")) == true else { return false }
            }
        }
        UserDefaults.standard.set(neu, forKey: Self.schluesselAn)
        if !neu { gesperrt = false; aktualisieren() }
        objectWillChange.send()
        return true
    }

    func setzeMinuten(_ m: Int) {
        UserDefaults.standard.set(m, forKey: Self.schluesselMinuten)
        objectWillChange.send()
    }

    // MARK: Ereignisse

    #if os(iOS)
    /// Hält die App nach dem Wechsel in den Hintergrund noch kurz wach, damit sie das Sperren des iPads
    /// mitbekommt (eine ruhende App erhält diese Meldung nicht) und sich dann sofort selbst sperrt.
    private var wachHalten: UIBackgroundTaskIdentifier = .invalid

    private func wachHaltenBeenden() {
        guard wachHalten != .invalid else { return }
        UIApplication.shared.endBackgroundTask(wachHalten)
        wachHalten = .invalid
    }
    #endif

    private func inDenHintergrund() {
        #if os(iOS)
        wachHaltenBeenden()
        wachHalten = UIApplication.shared.beginBackgroundTask(withName: "AppSperre") { [weak self] in
            MainActor.assumeIsolated { self?.wachHaltenBeenden() }
        }
        #endif
        hintergrundSeit = Date()
        automatischGefragt = false
        if an && minuten == 0 { sperren() }
    }

    private func automatischEntsperren() {
        guard gesperrt && an && !automatischGefragt else { return }
        automatischGefragt = true
        entsperren()
    }

    private func zurueck() {
        #if os(iOS)
        wachHaltenBeenden()
        #endif
        if let seit = hintergrundSeit, Date().timeIntervalSince(seit) >= Double(minuten * 60) { sperren() }
        hintergrundSeit = nil
    }

    private func beobachten() {
        func wenn(_ name: Notification.Name, _ zentrale: NotificationCenter = .default,
                  _ tun: @escaping @MainActor (AppSperre) -> Void) {
            beobachter.append(zentrale.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { tun(self) } }
            })
        }
        #if os(iOS)
        wenn(UIApplication.willResignActiveNotification) { $0.verdeckt = true; $0.aktualisieren() }
        wenn(UIApplication.didBecomeActiveNotification) { s in
            s.verdeckt = false
            s.aktualisieren()
            s.automatischEntsperren()
        }
        wenn(UIApplication.didEnterBackgroundNotification) { $0.inDenHintergrund() }
        wenn(UIApplication.willEnterForegroundNotification) { $0.zurueck() }
        wenn(UIApplication.protectedDataWillBecomeUnavailableNotification) { s in
            s.sperren()
            s.wachHaltenBeenden()
        }
        wenn(UIScene.didActivateNotification) { $0.aktualisieren() }
        #else
        wenn(NSApplication.didResignActiveNotification) { $0.inDenHintergrund() }
        wenn(NSApplication.didBecomeActiveNotification) { s in
            s.zurueck()
            s.automatischEntsperren()
        }
        let ws = NSWorkspace.shared.notificationCenter
        wenn(NSWorkspace.willSleepNotification, ws) { $0.sperren() }
        wenn(NSWorkspace.screensDidSleepNotification, ws) { $0.sperren() }
        wenn(NSWorkspace.sessionDidResignActiveNotification, ws) { $0.sperren() }
        wenn(Notification.Name("com.apple.screenIsLocked"), DistributedNotificationCenter.default()) { $0.sperren() }
        #endif
    }

    // MARK: Anzeige

    #if os(iOS)
    private var fenster: [UIWindow] = []

    /// Zeigt bzw. entfernt das Sperrfenster über allen Fenstern der App.
    func aktualisieren() {
        let zeigen = (gesperrt && an) || verdeckt
        if !zeigen {
            fenster.forEach { $0.isHidden = true }
            fenster = []
            return
        }
        let szenen = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for szene in szenen where !fenster.contains(where: { $0.windowScene === szene }) {
            let w = UIWindow(windowScene: szene)
            w.windowLevel = .alert + 10
            let vc = UIHostingController(rootView: SperrAnsicht(sperre: self))
            vc.view.backgroundColor = .clear
            w.rootViewController = vc
            w.isHidden = false
            fenster.append(w)
        }
    }
    #else
    /// Blätter und Vorschau-Fenster, die beim Sperren ausgeblendet wurden.
    private var ausgeblendet: [NSWindow] = []

    func aktualisieren() {
        // Beim App-Start gibt es NSApp noch nicht (Aufruf aus init): dann nichts auszublenden.
        guard let app = NSApp else { return }
        if gesperrt && an {
            for w in app.windows where w.isVisible && (w.isSheet || w is NSPanel) && w.alphaValue > 0 {
                w.alphaValue = 0
                w.ignoresMouseEvents = true
                ausgeblendet.append(w)
            }
        } else {
            for w in ausgeblendet { w.alphaValue = 1; w.ignoresMouseEvents = false }
            ausgeblendet = []
        }
    }
    #endif
}

/// Bildschirm der App-Sperre.
struct SperrAnsicht: View {
    @ObservedObject var sperre: AppSperre

    var body: some View {
        ZStack {
            Color(white: 0.97).ignoresSafeArea()
            VStack(spacing: 22) {
                AppSymbol(groesse: 120)
                if sperre.gesperrt && sperre.an {
                    Text("Lehrerpult ist gesperrt")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.primary)
                    Button {
                        sperre.entsperren()
                    } label: {
                        Label("Entsperren", systemImage: "lock.open")
                            .font(.headline)
                            .padding(.horizontal, 26).padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(sperre.pruefeGerade)
                    if let m = sperre.meldung {
                        Text(m)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 420)
                    }
                    if sperre.ohneGeraeteCode {
                        Button("Ohne Sperre öffnen") { sperre.ohneCodeOeffnen() }
                            .buttonStyle(.bordered)
                    }
                }
            }
            .padding(30)
        }
        .environment(\.colorScheme, .light)
    }
}

/// Mac: Inhalt eines Fensters überdecken, solange die App gesperrt ist.
/// (Auf dem iPad übernimmt das ein eigenes Fenster über allem.)
struct AppSperreModifier: ViewModifier {
    @ObservedObject private var sperre = AppSperre.shared

    func body(content: Content) -> some View {
        #if os(macOS)
        let zu = sperre.gesperrt && sperre.an
        ZStack {
            content
                .accessibilityHidden(zu)
                .allowsHitTesting(!zu)
            if zu {
                SperrAnsicht(sperre: sperre)
                    .transition(.opacity)
            }
        }
        #else
        content
            .onAppear { sperre.aktualisieren() }
        #endif
    }
}

extension View {
    func mitAppSperre() -> some View { modifier(AppSperreModifier()) }
}

/// Einstellungen der App-Sperre (im Bereich Sync → Datenschutz).
struct AppSperreEinstellungen: View {
    @ObservedObject private var sperre = AppSperre.shared

    var body: some View {
        Toggle("App-Sperre mit Face ID / Code", isOn: Binding(
            get: { sperre.an },
            set: { neu in Task { _ = await sperre.setzeAn(neu) } }))
        if sperre.an {
            Picker("Sperren nach", selection: Binding(get: { sperre.minuten }, set: { sperre.setzeMinuten($0) })) {
                ForEach(AppSperre.minutenWahl, id: \.self) { m in
                    Text(m == 0 ? "sofort" : "\(m) Minute\(m == 1 ? "" : "n")").tag(m)
                }
            }
            Button("Jetzt sperren", systemImage: "lock") { sperre.sperren() }
        }
    }
}
