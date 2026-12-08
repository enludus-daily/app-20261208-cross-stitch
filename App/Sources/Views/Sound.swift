import AVFoundation

/// 効果音（端末の中で作る。録音したファイルは持たない）。
/// 手芸の机：糸を選ぶポツ、針が布を抜けるシュッ（短い擦れ）、ばつの鉛筆のカリッ、列がそろう 2 音、
/// 糸が切れるプツッ（まちがい）、仕上がりのオルゴール 5 音、ほどける下がる音、糸通しのチリン。
/// 消音スイッチに従い、ほかのアプリの音と混ぜる（.ambient）
@MainActor
final class Sound {
    static let shared = Sound()

    enum Cue: Hashable { case pick, stitch, cross, line, snap, hint, win, lose, tap }

    static func play(_ cue: Cue, on: Bool) { shared.play(cue, on: on) }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Cue: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var prepared = false
    private let rate = 44_100.0
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)

    /// 音量の段階：操作 0.25・判定 0.4・ヒント 0.5・仕上がり 0.7
    private func volume(_ cue: Cue) -> Float {
        switch cue {
        case .pick, .stitch, .cross, .tap: 0.25
        case .line, .snap: 0.4
        case .hint: 0.5
        case .win, .lose: 0.7
        }
    }

    private func prepare() -> Bool {
        if prepared { return engine.isRunning || ((try? engine.start()) != nil) }
        guard let format else { return false }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        prepared = true
        return (try? engine.start()) != nil
    }

    func play(_ cue: Cue, on: Bool) {
        guard on, prepare(), engine.isRunning else { return }
        let buffer: AVAudioPCMBuffer
        if let b = buffers[cue] {
            buffer = b
        } else {
            guard let b = make(cue) else { return }
            buffers[cue] = b
            buffer = b
        }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.stop()
        player.volume = volume(cue)
        player.scheduleBuffer(buffer, at: nil, options: [])
        player.play()
    }

    private struct Tone {
        var freq: Double
        var amp: Double
        var decay: Double
        var delay: Double = 0
        var glide: Double? = nil
    }

    private func make(_ cue: Cue) -> AVAudioPCMBuffer? {
        switch cue {
        case .pick:
            return render(0.08, noise: 0.01, noiseDecay: 140, tones: [Tone(freq: 1046, amp: 0.08, decay: 60)])
        case .tap:
            return render(0.07, noise: 0.02, noiseDecay: 120, tones: [Tone(freq: 900, amp: 0.08, decay: 70)])
        case .stitch:
            // 針が布を抜けるシュッ（短い擦れ）と小さな芯の音
            return render(0.11, noise: 0.07, noiseDecay: 45, tones: [Tone(freq: 1760, amp: 0.03, decay: 60, glide: 2200)])
        case .cross:
            // 鉛筆のカリッ
            return render(0.07, noise: 0.05, noiseDecay: 110, tones: [Tone(freq: 2400, amp: 0.02, decay: 90)])
        case .line:
            // 列がそろう：上がる 2 音（木のビーズ）
            return render(0.4, noise: 0, tones: [Tone(freq: 784, amp: 0.1, decay: 14), Tone(freq: 1175, amp: 0.09, decay: 12, delay: 0.08)])
        case .snap:
            // 糸が切れるプツッ＋低いトン
            return render(0.25, noise: 0.12, noiseDecay: 160, tones: [Tone(freq: 196, amp: 0.13, decay: 22), Tone(freq: 147, amp: 0.08, decay: 18, delay: 0.05)])
        case .hint:
            return render(0.6, noise: 0, tones: [Tone(freq: 1319, amp: 0.08, decay: 7), Tone(freq: 1976, amp: 0.05, decay: 8, delay: 0.09)])
        case .win:
            // オルゴールの 5 音
            let notes = [523.0, 659.0, 784.0, 1047.0, 1319.0]
            return render(1.8, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.09, decay: 2.8, delay: Double(i) * 0.13) } + [Tone(freq: 2093, amp: 0.03, decay: 3, delay: 0.52)])
        case .lose:
            return render(1.0, noise: 0.02, noiseDecay: 6, tones: [Tone(freq: 392, amp: 0.1, decay: 4, glide: 330), Tone(freq: 262, amp: 0.1, decay: 3, delay: 0.26, glide: 220)])
        }
    }

    private func render(_ seconds: Double, noise: Double, noiseDecay: Double = 60, tones: [Tone]) -> AVAudioPCMBuffer? {
        guard let format else { return nil }
        let frames = AVAudioFrameCount(seconds * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        var rng = SeededRandom(seed: 30)
        var phases = Array(repeating: 0.0, count: tones.count)
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            var v = 0.0
            for (k, p) in tones.enumerated() where t >= p.delay {
                let local = t - p.delay
                var f = p.freq
                if let to = p.glide {
                    let x = min(1, local / max(0.01, seconds - p.delay))
                    f = p.freq + (to - p.freq) * x
                }
                phases[k] += 2 * .pi * f / rate
                let attack = min(1, local / 0.003)
                v += sin(phases[k]) * p.amp * exp(-local * p.decay) * attack
            }
            if noise > 0 {
                v += (rng.double() * 2 - 1) * noise * exp(-t * noiseDecay)
            }
            let tail = min(1, (seconds - t) / 0.01)
            data[i] = Float(max(-1, min(1, v * tail)))
        }
        return buffer
    }
}
