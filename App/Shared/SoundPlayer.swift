import AVFoundation
import VatraAudio
import VatraCore

/// Redă sunetele și muzica sintetizate. Folosit și pe telefon, și pe ceas.
final class SoundPlayer {
    private let engine = AVAudioEngine(), work = DispatchQueue(label: "vatra.sunet", qos: .utility)
    private let format = AVAudioFormat(standardFormatWithSampleRate: Synth.rate, channels: 1)!
    private var voices: [AVAudioPlayerNode] = [], next = 0
    private let songs = [AVAudioPlayerNode(), AVAudioPlayerNode()]
    private var active = 0, levels: [Float] = [0, 0], wanted: Track?
    private var buffers: [SFX: AVAudioPCMBuffer] = [:], tracks: [Track: AVAudioPCMBuffer] = [:], last: [SFX: Double] = [:]
    private var running = false, observers: [NSObjectProtocol] = []
    var effects: Float = 0.8, music: Float = 0.5

    init(voices n: Int = 14) {
        for _ in 0..<n { let v = AVAudioPlayerNode(); engine.attach(v); engine.connect(v, to: engine.mainMixerNode, format: format); voices.append(v) }
        for s in songs { engine.attach(s); engine.connect(s, to: engine.mainMixerNode, format: format) }
        work.async { [weak self] in
            for s in SFX.allCases { guard let self else { return }; if let b = self.buffer(s.render()) { DispatchQueue.main.async { self.buffers[s] = b } } }
        }
        let c = NotificationCenter.default
        observers.append(c.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in self?.restart() })
        observers.append(c.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            if (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.ended.rawValue { self?.restart() } else { self?.running = false }
        })
    }
    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    private func buffer(_ s: [Float]) -> AVAudioPCMBuffer? {
        guard !s.isEmpty, let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(s.count)) else { return nil }
        b.frameLength = AVAudioFrameCount(s.count)
        s.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress!, count: s.count) }
        return b
    }
    func start() {
        guard !(running && engine.isRunning) else { return }
        // „ambient” respectă butonul de silențios și nu oprește muzica altor aplicații
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        do { try engine.start(); voices.forEach { $0.play() }; songs.forEach { $0.play() }; running = true } catch { running = false }
        if running, let w = wanted { wanted = nil; play(w) } // melodia cerută cât timp sunetul era oprit
    }
    func stop() { guard running else { return }; running = false; engine.pause() }
    private func restart() {
        running = false; start()
    }

    func play(_ s: SFX, volume: Float = 1, pan: Float = 0) {
        guard running, engine.isRunning, effects > 0.01, let b = buffers[s] else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if now - (last[s] ?? 0) < 0.05 { return } // aceeași lovitură pe mai mulți dușmani sună o dată
        last[s] = now
        let v = voices[next]; next = (next + 1) % voices.count
        v.volume = min(1, s.gain * volume * effects); v.pan = max(-0.8, min(0.8, pan))
        v.scheduleBuffer(b, at: nil, options: .interrupts)
        if !v.isPlaying { v.play() }
    }
    /// Sunetele evenimentelor, cu volum după distanța față de erou.
    func play(_ events: [SimEvent], hero: Vec2) {
        for e in events {
            guard let s = SoundMap.sound(for: e) else { continue }
            var vol = s.volume, pan: Float = 0
            if let p = s.at { let d = p - hero, l = d.length; if l > 14 { continue }; vol *= Float(1 - l / 18); pan = Float((d.x - d.y) / 14) }
            play(s.sfx, volume: vol, pan: pan)
        }
    }

    func play(_ t: Track?) {
        guard t != wanted else { return }
        wanted = t
        guard let t else { return }
        if let b = tracks[t] { begin(b); return }
        work.async { [weak self] in
            guard let self, let b = self.buffer(t.render()) else { return }
            DispatchQueue.main.async { if self.tracks.count > 3 { self.tracks.removeAll() }; self.tracks[t] = b; if self.wanted == t { self.begin(b) } }
        }
    }
    private func begin(_ b: AVAudioPCMBuffer) {
        guard running, engine.isRunning else { return }
        active = 1 - active
        songs[active].stop(); songs[active].volume = 0; levels[active] = 0
        songs[active].scheduleBuffer(b, at: nil, options: .loops); songs[active].play()
    }
    /// Trecere lină între melodii; se apelează la fiecare cadru.
    func update(_ dt: Double) {
        guard running, engine.isRunning else { return }
        for k in 0..<2 {
            let goal: Float = k == active && wanted != nil ? 1 : 0
            guard levels[k] != goal || goal == 1 else { continue }
            levels[k] += max(-Float(dt) * 0.9, min(Float(dt) * 0.9, goal - levels[k]))
            songs[k].volume = levels[k] * music * 0.55
        }
    }
}
