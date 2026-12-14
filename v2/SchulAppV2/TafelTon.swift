import AVFoundation

/// Töne der Tafel: Signalton (Timer, Geräuschbudget) und Klangkulisse (Rauschen), ohne Audiodateien.
@MainActor
final class TafelTon {
    static let shared = TafelTon()

    private let engine = AVAudioEngine()
    private let spieler = AVAudioPlayerNode()
    private var rauschen: [UUID: AVAudioSourceNode] = [:]
    private var lautstaerke: [UUID: AVAudioMixerNode] = [:]
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    private init() {
        engine.attach(spieler)
        engine.connect(spieler, to: engine.mainMixerNode, format: format)
    }

    private func starten() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        if !engine.isRunning { try? engine.start() }
    }

    /// Drei kurze Pieptöne (880 Hz) wie in V1.
    func piep() {
        starten()
        let rate = format.sampleRate
        let laenge = AVAudioFrameCount(rate * 1.05)
        guard let puffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: laenge),
              let kanal = puffer.floatChannelData?[0] else { return }
        puffer.frameLength = laenge
        for i in 0..<Int(laenge) {
            let t = Double(i) / rate
            let inPuls = t.truncatingRemainder(dividingBy: 0.35)
            var a = 0.0
            if inPuls < 0.3 {
                // Kurzer Anstieg, dann Ausklingen
                a = inPuls < 0.02 ? inPuls / 0.02 : exp(-(inPuls - 0.02) * 12)
            }
            kanal[i] = Float(sin(2 * .pi * 880 * t) * a * 0.3)
        }
        spieler.scheduleBuffer(puffer, at: nil)
        spieler.play()
    }

    func laeuft(_ id: UUID) -> Bool { rauschen[id] != nil }

    /// Rauschen: „brown“ (Meer), „pink“ (Regen), „white“ (weißes Rauschen).
    func rauschenStarten(_ id: UUID, art: String, staerke: Double) {
        rauschenStoppen(id)
        starten()
        let knoten = TafelTon.rauschKnoten(art: art, format: format)
        let mixer = AVAudioMixerNode()
        engine.attach(knoten)
        engine.attach(mixer)
        engine.connect(knoten, to: mixer, format: format)
        engine.connect(mixer, to: engine.mainMixerNode, format: format)
        mixer.outputVolume = Float(staerke)
        rauschen[id] = knoten
        lautstaerke[id] = mixer
        if !engine.isRunning { try? engine.start() }
    }

    /// Außerhalb des MainActors, weil der Block im Audio-Thread läuft.
    private nonisolated static func rauschKnoten(art: String, format: AVAudioFormat) -> AVAudioSourceNode {
        let z = RauschZustand()
        return AVAudioSourceNode(format: format) { _, _, frames, liste -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(liste)
            guard let p = abl.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            for i in 0..<Int(frames) { p[i] = Float(z.naechster(art)) }
            return noErr
        }
    }

    func staerke(_ id: UUID, _ v: Double) { lautstaerke[id]?.outputVolume = Float(v) }

    func rauschenStoppen(_ id: UUID) {
        if let k = rauschen.removeValue(forKey: id) { engine.detach(k) }
        if let m = lautstaerke.removeValue(forKey: id) { engine.detach(m) }
    }

    func allesStoppen() { for id in Array(rauschen.keys) { rauschenStoppen(id) } }
}

private final class RauschZustand: @unchecked Sendable {
    var last = 0.0, b0 = 0.0, b1 = 0.0, b2 = 0.0

    func naechster(_ art: String) -> Double {
        let w = Double.random(in: -1...1)
        switch art {
        case "brown":
            last = (last + 0.02 * w) / 1.02
            return last * 3.5
        case "pink":
            b0 = 0.99765 * b0 + w * 0.099; b1 = 0.963 * b1 + w * 0.2965; b2 = 0.57 * b2 + w * 1.0526
            return (b0 + b1 + b2 + w * 0.1848) * 0.11
        default:
            return w * 0.25
        }
    }
}
