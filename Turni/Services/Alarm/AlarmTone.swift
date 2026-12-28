import AVFoundation

/// Suono ripetuto mentre si risolvono i calcoli. Si sente anche con il telefono in silenzioso.
@MainActor
final class AlarmTone {
    private var player: AVAudioPlayer?

    var isPlaying: Bool { player?.isPlaying ?? false }

    func play() {
        guard !isPlaying else { return }
        if player == nil {
            player = try? AVAudioPlayer(data: Self.wave)
            player?.numberOfLoops = -1
        }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback)
        try? session.setActive(true)
        player?.play()
    }

    func stop() {
        player?.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Tre bip e una pausa (WAV mono a 16 bit, 1,2 secondi).
    private static let wave: Data = {
        let rate = 22_050
        let count = rate * 12 / 10
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8); append(UInt32(36 + count * 2))
        data.append(contentsOf: "WAVEfmt ".utf8); append(UInt32(16))
        append(UInt16(1)); append(UInt16(1))
        append(UInt32(rate)); append(UInt32(rate * 2))
        append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: "data".utf8); append(UInt32(count * 2))
        for i in 0..<count {
            let t = Double(i) / Double(rate)
            let beep = t.truncatingRemainder(dividingBy: 0.2)
            let isOn = t < 0.6 && beep < 0.12
            // Attacco e rilascio brevi, per evitare i clic.
            let envelope = isOn ? min(1, beep / 0.005, (0.12 - beep) / 0.005) : 0
            append(Int16(sin(2 * .pi * 988 * t) * envelope * 28_000))
        }
        return data
    }()
}
