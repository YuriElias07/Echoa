import AVFAudio

/// A whole audio file mixed down to one channel, ready for a render thread to read.
nonisolated struct MonoSamples: Sendable {
    private(set) var samples: [Float]
    /// How far to advance per 48 kHz output frame so the file plays at its natural pitch.
    let playbackStep: Double

    init(url: URL) throws {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        guard let capacity = AVAudioFrameCount(exactly: file.length), capacity > 1,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: capacity) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try file.read(into: buffer)
        guard let channels = buffer.floatChannelData, buffer.frameLength > 1 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let channelCount = Int(buffer.format.channelCount)
        samples = (0..<Int(buffer.frameLength)).map { frame in
            var sum: Float = 0
            for channel in 0..<channelCount { sum += channels[channel][frame] }
            return sum / Float(channelCount)
        }
        playbackStep = buffer.format.sampleRate / 48_000
    }

    /// Blend the end into the beginning once, before playback starts.
    mutating func blendLoopSeam(seconds: Double) {
        guard seconds.isFinite, seconds > 0 else { return }
        let count = Int(min(Double(samples.count / 2), seconds * 48_000 * playbackStep))
        guard count > 1 else { return }
        let tail = samples.count - count
        for index in 0..<count {
            let phase = Float(index) / Float(count - 1) * .pi / 2
            samples[index] = samples[tail + index] * cos(phase) + samples[index] * sin(phase)
        }
        samples.removeLast(count)
    }
}
