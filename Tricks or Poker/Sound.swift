import AVFoundation

/// Game sounds, all synthesized in the background at launch — there are no audio files.
/// A card snap, a chime, a button blip, a razz, chips clinking, a jackpot fanfare, the Queen of Spades'
/// kiss and laugh (the same ones as Card Sharks Island), and the Queen of Diamonds' sparkling shimmer.
final class Sound {
    enum Effect: String { case card, chime, beep, razz, chips, fanfare, kiss, queenLaugh, sparkle }

    static let shared = Sound()
    static let enabledKey = "soundOn"

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let blipPlayer = AVAudioPlayerNode()     // card snaps and blips never cut off other sounds
    private let format = AVAudioFormat(standardFormatWithSampleRate: Synth.rate, channels: 1)!
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private let speech = AVSpeechSynthesizer()

    var enabled: Bool { UserDefaults.standard.object(forKey: Sound.enabledKey) as? Bool ?? true }

    private init() {
        #if os(iOS) || os(visionOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
        for node in [player, blipPlayer] {
            engine.attach(node)
            if #available(iOS 27, macOS 27, visionOS 27, *) {
                try? engine.connectNode(node, to: engine.mainMixerNode, format: format)
            } else {
                engine.connect(node, to: engine.mainMixerNode, format: format)
            }
        }
        Task.detached(priority: .userInitiated) {
            let waves = Synth.all()
            await self.load(waves)
        }
    }

    private func load(_ waves: [String: [Float]]) {
        for (name, samples) in waves {
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))!
            buffer.frameLength = AVAudioFrameCount(samples.count)
            samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
            buffers[name] = buffer
        }
    }

    func play(_ effect: Effect) {
        guard enabled, let buffer = buffers[effect.rawValue] else { return }
        if !engine.isRunning { try? engine.start() }
        let node = switch effect {
        case .card, .beep: blipPlayer
        default: player
        }
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if #available(iOS 27, macOS 27, visionOS 27, *) {
            try? node.playAudio()
        } else {
            node.play()
        }
    }

    func card() { play(.card) }
    func chime() { play(.chime) }
    func beep() { play(.beep) }
    func razz() { play(.razz) }
    func chips() { play(.chips) }

    /// The dealer's voice.
    func speak(_ text: String) {
        guard enabled else { return }
        let u = AVSpeechUtterance(string: text)
        u.rate = 0.46
        u.pitchMultiplier = 1.1
        speech.stopSpeaking(at: .immediate)
        speech.speak(u)
    }
}

/// Pure waveform math, safe to run off the main thread.
nonisolated enum Synth {
    static let rate = 44_100.0

    static func all() -> [String: [Float]] {
        var w: [String: [Float]] = [:]
        var noise = Noise(seed: 7)

        // Chime: an E6 bell strike with inharmonic overtones, ringing out.
        w["chime"] = render(seconds: 1.4) { t in
            let f = 1318.5
            let tone = sin(2 * .pi * f * t) * exp(-3 * t)
                + 0.5 * sin(2 * .pi * f * 2.76 * t) * exp(-5 * t)
                + 0.25 * sin(2 * .pi * f * 5.4 * t) * exp(-9 * t)
            return 0.22 * min(1, t / 0.002) * tone
        }

        // Razz: two detuned, sagging sawtooth buzzes with a raspberry flutter.
        w["razz"] = render(seconds: 0.85) { t in
            let sag = 1 - 0.12 * t
            let buzz = saw(92 * sag * t) + saw(97 * sag * t)
            let flutter = 0.65 + 0.35 * sin(2 * .pi * 28 * t)
            let env = min(1, t / 0.01) * min(1, (0.85 - t) / 0.12)
            return 0.14 * buzz * flutter * env
        }

        // Beep: a quick upward "blip" with a soft click at the front.
        w["beep"] = render(seconds: 0.11) { t in
            let phase = 2 * .pi * (900 * t + 2600 * t * t)
            let click = t < 0.004 ? (1 - t / 0.004) * 0.5 : 0
            return 0.2 * (sin(phase) * exp(-32 * t) * min(1, t / 0.002) + click)
        }

        // Card: a short snap of noise with a soft card-on-felt thump.
        w["card"] = render(seconds: 0.12) { t in
            let snap = noise.next() * exp(-60 * t)
            return 0.3 * snap + 0.2 * sin(2 * .pi * 140 * t) * exp(-40 * t)
        }

        // Chips: a handful of clay chips clicking onto a stack.
        let clicks = [0.0, 0.05, 0.11, 0.16, 0.24, 0.3]
        w["chips"] = render(seconds: 0.5) { t in
            var out = 0.0
            for (i, c) in clicks.enumerated() {
                let s = t - c
                guard s > 0 else { continue }
                let f = 2400.0 + Double(i % 3) * 380
                out += exp(-90 * s) * (0.5 * sin(2 * .pi * f * s) + 0.3 * sin(2 * .pi * f * 1.7 * s))
            }
            return 0.18 * out + 0.05 * noise.next() * exp(-30 * t)
        }

        // Fanfare: "ta-ta-ta-TAAA" (C5 E5 G5 C6), swelling into a held C-major chord under a chime shower.
        let calls: [(start: Double, length: Double, freq: Double)] = [
            (0.00, 0.14, 523.25), (0.16, 0.14, 659.25), (0.32, 0.14, 783.99), (0.48, 2.10, 1046.5),
            (0.48, 2.10, 523.25), (0.48, 2.10, 659.25), (0.48, 2.10, 783.99),
        ]
        let chimes = [2093.0, 2637.0, 3136.0, 2349.3, 3520.0, 2793.8, 4186.0, 3951.1]
        w["fanfare"] = render(seconds: 3.2) { t in
            var out = 0.0
            for c in calls {
                let s = t - c.start
                guard s > 0, s < c.length else { continue }
                let env = min(1, s / 0.02) * min(1, (c.length - s) / 0.25) * (c.length > 1 ? exp(-0.35 * s) : 1)
                out += 0.055 * env * brass(c.freq, s)
            }
            for n in 0..<28 {
                let s = t - 0.55 - Double(n) * 0.075
                guard s > 0, s < 0.6 else { continue }
                out += 0.045 * exp(-7 * s) * min(1, s / 0.003) * sin(2 * .pi * chimes[(n * 5) % chimes.count] * s)
            }
            return out
        }

        // Kiss: a lip smack, then a breathy, sliding "mwah".
        var breath = 0.0
        w["kiss"] = render(seconds: 0.75) { t in
            let n = noise.next()
            breath += (n - breath) * 0.25
            let smack = (0.5 * n + sin(2 * .pi * 1_900 * t)) * exp(-90 * t)
            let s = t - 0.07
            guard s > 0 else { return 0.4 * smack }
            let f = 330 - 110 * min(1, s / 0.5)
            let open = min(1, s / 0.18)
            var voice = 0.0
            for k in 1...6 { voice += sin(2 * .pi * Double(k) * f * s) * pow(open, Double(k - 1) * 0.5) / Double(k) }
            let env = min(1, s / 0.04) * min(1, (0.68 - s) / 0.25)
            return 0.4 * smack * exp(-40 * s) + max(0, env) * (0.16 * voice + 0.12 * breath)
        }

        // The Queen of Spades' laugh: a run of breathy, falling "ha"s, ending in a long "haaa".
        var air = 0.0
        let beat = 0.22, has = 10   // a quick, breathy "ha" rhythm
        w["queenLaugh"] = render(seconds: beat * Double(has) + 0.75) { t in
            let n = noise.next()
            air += (n - air) * 0.3
            let i = min(has, Int(t / beat))
            let s = t - Double(i) * beat
            let len = i == has ? 0.7 : beat * 0.75
            guard s < len else { return 0 }
            let f = (560 - 16 * Double(i)) * (1 - 0.12 * s / len)
            let env = min(1, s / 0.015) * min(1, (len - s) / 0.06) * (1 - 0.04 * Double(i))
            var voice = 0.0
            for k in 1...7 {
                let fk = Double(k) * f
                voice += sin(2 * .pi * fk * t) * (fk > 700 && fk < 1_400 ? 1.0 : 0.35) / Double(k)
            }
            let h = exp(-30 * s)
            return env * (0.17 * voice * (1 - 0.6 * h) + (0.08 + 0.25 * h) * air)
        }

        // Sparkle: the Queen of Diamonds' diamond — a rising glassy shimmer that rings on and on.
        let sparkleNotes = [1567.98, 1975.53, 2349.32, 2637.02, 3135.96, 3951.07, 4698.63, 5274.04]
        w["sparkle"] = render(seconds: 2.6) { t in
            var out = 0.0
            for (i, f) in sparkleNotes.enumerated() {
                let s = t - Double(i) * 0.09
                guard s > 0 else { continue }
                out += exp(-2.2 * s) * min(1, s / 0.003) * (sin(2 * .pi * f * s) + 0.3 * sin(2 * .pi * f * 2.01 * s))
            }
            let shimmer = 0.6 + 0.4 * sin(2 * .pi * 9 * t)
            return 0.06 * out * shimmer
        }
        return w
    }

    /// Deterministic white noise, so the effects sound the same every launch.
    struct Noise {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 11) / Double(1 << 53) * 2 - 1
        }
    }

    private static func saw(_ x: Double) -> Double { 2 * (x - (x + 0.5).rounded(.down)) }

    private static func brass(_ f: Double, _ t: Double) -> Double {
        let vib = 1 + 0.004 * sin(2 * .pi * 5.5 * t) * min(1, max(0, t - 0.2) / 0.3)
        var v = 0.0
        for k in 1...6 { v += sin(2 * .pi * Double(k) * f * vib * t) / pow(Double(k), 1.2) }
        return v
    }

    private static func render(seconds: Double, _ wave: (Double) -> Double) -> [Float] {
        (0..<Int(seconds * rate)).map { Float(wave(Double($0) / rate)) }
    }
}
