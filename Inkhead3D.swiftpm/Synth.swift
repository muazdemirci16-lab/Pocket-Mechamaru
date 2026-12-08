import AVFoundation

/// A tiny synthesizer: square, triangle and saw voices with a falling envelope,
/// plus a swinging bass loop in the spirit of an old cartoon band.
final class Synth {
    static let shared = Synth()

    enum Sound { case shot, jump, dash, hurt, parry, ex, thud, throwIt, spit, boing, ding, splash, beam, blob, hit, ko, die, step, coin }

    private struct Voice {
        var f: Double
        var slide: Double
        var dur: Double
        var vol: Double
        var wave: Int
        var delay: Double
        var t: Double = 0
        var ph: Double = 0
    }

    private var voices: [Voice] = []
    private let lock = NSLock()
    private let engine = AVAudioEngine()
    private var sampleRate: Double = 44100
    private var started = false
    var muted = false
    var tempo: Double = 0.21
    private var acc: Double = 0
    private var stepIndex = 0

    func start() {
        guard !started else { return }
        started = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let outFormat = engine.outputNode.inputFormat(forBus: 0)
        sampleRate = outFormat.sampleRate > 0 ? outFormat.sampleRate : 44100
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }
        let src = AVAudioSourceNode(format: fmt) { [weak self] _, _, frameCount, abl -> OSStatus in
            guard let self = self else { return noErr }
            let bufs = UnsafeMutableAudioBufferListPointer(abl)
            guard let data = bufs[0].mData else { return noErr }
            self.render(data.assumingMemoryBound(to: Float.self), Int(frameCount))
            return noErr
        }
        engine.attach(src)
        engine.connect(src, to: engine.mainMixerNode, format: fmt)
        engine.mainMixerNode.outputVolume = 0.6
        do { try engine.start() } catch { started = false }
    }

    private func render(_ out: UnsafeMutablePointer<Float>, _ n: Int) {
        lock.lock()
        defer { lock.unlock() }
        let dt = 1.0 / sampleRate
        for i in 0..<n {
            var s = 0.0
            for k in voices.indices {
                if voices[k].delay > 0 { voices[k].delay -= dt; continue }
                if voices[k].t >= voices[k].dur { continue }
                let v = voices[k]
                let k01 = v.t / v.dur
                let f = v.f * pow(v.slide, k01)
                var ph = v.ph + f * dt
                if ph >= 1 { ph -= floor(ph) }
                let w: Double
                switch v.wave {
                case 0: w = ph < 0.5 ? 1 : -1
                case 1: w = 4 * abs(ph - 0.5) - 1
                default: w = 2 * ph - 1
                }
                s += w * v.vol * pow(0.0008, k01)
                voices[k].ph = ph
                voices[k].t += dt
            }
            out[i] = Float(max(-1, min(1, s)))
        }
        voices.removeAll { $0.delay <= 0 && $0.t >= $0.dur }
    }

    func tone(_ f: Double, _ dur: Double, wave: Int, vol: Double, slide: Double = 1, delay: Double = 0) {
        guard started, !muted else { return }
        lock.lock()
        if voices.count < 40 { voices.append(Voice(f: f, slide: slide, dur: dur, vol: vol, wave: wave, delay: delay)) }
        lock.unlock()
    }

    func play(_ s: Sound) {
        switch s {
        case .shot: tone(900, 0.05, wave: 0, vol: 0.02, slide: 0.5)
        case .jump: tone(300, 0.15, wave: 0, vol: 0.07, slide: 2.5)
        case .dash: tone(200, 0.18, wave: 2, vol: 0.07, slide: 0.3)
        case .hurt: tone(220, 0.35, wave: 2, vol: 0.15, slide: 0.3)
        case .parry: tone(880, 0.12, wave: 0, vol: 0.1); tone(1320, 0.2, wave: 0, vol: 0.09, delay: 0.1)
        case .ex: tone(160, 0.3, wave: 2, vol: 0.13, slide: 3)
        case .thud: tone(90, 0.3, wave: 1, vol: 0.35, slide: 0.4)
        case .throwIt: tone(500, 0.12, wave: 1, vol: 0.08, slide: 0.5)
        case .spit: tone(420, 0.1, wave: 0, vol: 0.05, slide: 0.6)
        case .boing: tone(160, 0.35, wave: 1, vol: 0.18, slide: 3)
        case .ding: tone(1500, 0.15, wave: 1, vol: 0.07)
        case .splash: tone(300, 0.3, wave: 2, vol: 0.07, slide: 0.3)
        case .beam: tone(80, 0.6, wave: 2, vol: 0.18, slide: 1.5)
        case .blob: tone(140, 0.2, wave: 1, vol: 0.1, slide: 0.6)
        case .hit: tone(140, 0.04, wave: 0, vol: 0.03, slide: 0.7)
        case .ko: tone(523, 0.2, wave: 0, vol: 0.12); tone(659, 0.2, wave: 0, vol: 0.12, delay: 0.12); tone(784, 0.5, wave: 0, vol: 0.12, delay: 0.24)
        case .die: tone(400, 0.8, wave: 1, vol: 0.15, slide: 0.25)
        case .step: tone(180, 0.05, wave: 1, vol: 0.04, slide: 0.8)
        case .coin: tone(988, 0.1, wave: 0, vol: 0.08); tone(1319, 0.25, wave: 0, vol: 0.08, delay: 0.1)
        }
    }

    private static let prog: [[Double]] = [[48, 52, 55, 58], [45, 49, 52, 55], [50, 53, 57, 60], [43, 47, 50, 53]]
    private func mtof(_ m: Double) -> Double { 440 * pow(2, (m - 69) / 12) }

    /// Call every frame; schedules the next steps of the swing loop.
    func music(_ dt: Double) {
        guard started, !muted else { return }
        acc += dt
        while acc >= tempo {
            acc -= tempo
            let bar = (stepIndex / 8) % 4, s = stepIndex % 8, ch = Synth.prog[bar]
            let swing = s % 2 == 1 ? tempo * 0.3 : 0
            if s % 2 == 0 { tone(mtof(ch[s / 2] - 12), tempo * 1.7, wave: 1, vol: 0.2, delay: swing) }
            if s == 2 || s == 6 { for nn in ch.dropFirst() { tone(mtof(nn), 0.1, wave: 0, vol: 0.016, delay: swing) } }
            if s % 2 == 1 { tone(5200, 0.025, wave: 0, vol: 0.005, delay: swing) }
            if Double.random(in: 0...1) < 0.4 {
                let note = ch[Int.random(in: 0..<4)] + 12 + (Double.random(in: 0...1) < 0.3 ? 12 : 0)
                tone(mtof(note), tempo * 0.8, wave: 1, vol: 0.05, delay: swing)
            }
            stepIndex += 1
        }
    }
}
