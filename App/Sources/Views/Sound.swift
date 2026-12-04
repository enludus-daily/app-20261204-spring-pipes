import AVFoundation

/// 効果音（端末の中で作る。録音したファイルは持たない）。
/// 雪山の露天：木の札を押すコトッ、管を回すカチッ、銅の管を置くカン、置けないゴトッ、湯が流れるざあっ、
/// 動物が湯に入るちゃぷん、全員入ったときのベルの和音、帰ってしまうときの下がる音。
/// 消音スイッチに従い、ほかのアプリの音と混ぜる（.ambient）
@MainActor
final class Sound {
    static let shared = Sound()

    enum Cue: Hashable { case tap, turn, clink, thud, flow, splash, leave, clear }

    static func play(_ cue: Cue, on: Bool) { shared.play(cue, on: on) }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Cue: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var prepared = false
    private let rate = 44_100.0
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)

    /// 音量の段階：押す 0.3・置く 0.45・流す 0.5・入る 0.6・帰る 0.7・全員 0.8
    private func volume(_ cue: Cue) -> Float {
        switch cue {
        case .tap, .turn: 0.3
        case .clink, .thud: 0.45
        case .flow: 0.5
        case .splash: 0.6
        case .leave: 0.7
        case .clear: 0.8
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
        case .tap:
            // 木の札のコトッ
            return render(0.08, noise: 0.03, noiseDecay: 120, tones: [Tone(freq: 620, amp: 0.14, decay: 60), Tone(freq: 1240, amp: 0.05, decay: 80)])
        case .turn:
            // 管を回すカチッ
            return render(0.07, noise: 0.05, noiseDecay: 220, tones: [Tone(freq: 2100, amp: 0.08, decay: 90)])
        case .clink:
            // 銅の管を置くカン
            return render(0.35, noise: 0, tones: [Tone(freq: 1320, amp: 0.12, decay: 14), Tone(freq: 2970, amp: 0.05, decay: 20), Tone(freq: 3650, amp: 0.03, decay: 26)])
        case .thud:
            return render(0.16, noise: 0.04, noiseDecay: 40, tones: [Tone(freq: 150, amp: 0.2, decay: 24)])
        case .flow:
            // 湯が流れるざあっ（雑音の山）
            return render(0.9, noise: 0.12, noiseDecay: 2.6, tones: [Tone(freq: 320, amp: 0.05, decay: 3, glide: 260)])
        case .splash:
            // ちゃぷん＋小さな鈴
            return render(0.7, noise: 0.08, noiseDecay: 14, tones: [Tone(freq: 700, amp: 0.12, decay: 12, glide: 1100), Tone(freq: 1760, amp: 0.08, decay: 5, delay: 0.12)])
        case .leave:
            let notes = [523.0, 466.0, 392.0]
            return render(1.0, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.14, decay: 3.2, delay: Double(i) * 0.17) })
        case .clear:
            // 山小屋のベルの和音
            let notes = [784.0, 988.0, 1175.0, 1568.0]
            return render(1.6, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.13, decay: 2.6, delay: Double(i) * 0.1) })
        }
    }

    private func render(_ seconds: Double, noise: Double, noiseDecay: Double = 60, tones: [Tone]) -> AVAudioPCMBuffer? {
        guard let format else { return nil }
        let frames = AVAudioFrameCount(seconds * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        var rng = SeededRandom(seed: 27)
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
