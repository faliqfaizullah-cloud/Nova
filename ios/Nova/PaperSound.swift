import AVFoundation

struct SeededRNG: RandomNumberGenerator {
    var s: UInt64
    mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// Synthesises a paper-sliding swish at runtime (no audio files needed).
final class PaperSound {
    static let shared = PaperSound()
    private var buffers: [Data] = []
    private var players: [AVAudioPlayer] = []
    private var next = 0

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        buffers = [gen(seed: 1, dur: 0.46), gen(seed: 2, dur: 0.40), gen(seed: 3, dur: 0.52)]
    }

    func play() {
        let data = buffers[next % buffers.count]
        next += 1
        guard let p = try? AVAudioPlayer(data: data) else { return }
        p.volume = 0.9
        p.prepareToPlay()
        p.play()
        players = players.filter { $0.isPlaying }
        players.append(p)
    }

    private func gen(seed: UInt64, dur: Double) -> Data {
        let sr = 22050
        let n = Int(Double(sr) * dur)
        var rng = SeededRNG(s: seed)
        var pcm = [Int16](repeating: 0, count: n)
        var lp1: Float = 0, lp2: Float = 0
        for i in 0..<n {
            let t = Float(i) / Float(n)
            let rise: Float = t < 0.14 ? powf(t / 0.14, 1.5) : expf(-(t - 0.14) * 5.2)
            let bump: Float = 0.22 * expf(-powf((t - 0.74) / 0.06, 2))
            let env = rise + bump
            let noise = Float.random(in: -1...1, using: &rng)
            lp1 += 0.46 * (noise - lp1)
            lp2 += 0.035 * (lp1 - lp2)
            var s = (lp1 - lp2) * env * 1.9
            if Float.random(in: 0...1, using: &rng) < 0.012 {
                s += (Float.random(in: 0...1, using: &rng) - 0.5) * 0.9 * env
            }
            pcm[i] = Int16(max(-1, min(1, s)) * 0.85 * 32767)
        }
        // minimal WAV container
        var d = Data()
        func str(_ x: String) { d.append(contentsOf: Array(x.utf8)) }
        func u32(_ v: UInt32) { var v = v.littleEndian; withUnsafeBytes(of: &v) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { var v = v.littleEndian; withUnsafeBytes(of: &v) { d.append(contentsOf: $0) } }
        let bytes = UInt32(n * 2)
        str("RIFF"); u32(36 + bytes); str("WAVE"); str("fmt "); u32(16); u16(1); u16(1)
        u32(UInt32(sr)); u32(UInt32(sr * 2)); u16(2); u16(16); str("data"); u32(bytes)
        pcm.withUnsafeBytes { d.append(contentsOf: $0) }
        return d
    }
}
