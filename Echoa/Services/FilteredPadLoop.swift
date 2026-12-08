import AVFAudio
import RealityKit
import Synchronization

/// A mono loop rendered as a point source by RealityKit.
nonisolated final class FilteredPadLoop: @unchecked Sendable {
    static let fadeOutMilliseconds = 1_000
    private let samples: [Float]
    private let playbackStep: Double
    private let minimumCutoffHz: Float
    private let cutoff = Atomic<Float>(1)
    private let isAudible = Atomic<Bool>(false)
    // Only the generator's render thread accesses these values.
    private var cursor = 0.0
    private var firstStage: Float = 0
    private var secondStage: Float = 0
    private var coefficient: Float = 1
    private var envelope: Float = 0

    init(url: URL, minimumCutoffHz: Float = 180) throws {
        self.minimumCutoffHz = minimumCutoffHz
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

    func setCutoff(_ value: Float) {
        let frequency = minimumCutoffHz * powf(18_000 / minimumCutoffHz, value)
        cutoff.store(value >= 1 ? 1 : 1 - expf(-2 * .pi * frequency / 48_000), ordering: .relaxed)
    }

    func setAudible(_ value: Bool) {
        isAudible.store(value, ordering: .relaxed)
    }

    func render(_ output: UnsafeMutablePointer<AudioBufferList>, frames: Int) -> OSStatus {
        let buffers = UnsafeMutableAudioBufferListPointer(output)
        guard buffers.count == 1, let destination = buffers[0].mData?.assumingMemoryBound(to: Float.self) else {
            return kAudio_ParamError
        }
        let target = cutoff.load(ordering: .relaxed)
        let isFadingIn = isAudible.load(ordering: .relaxed)
        let gainStep: Float = isFadingIn ? 1 / 4_800 : -1 / (48 * Float(Self.fadeOutMilliseconds))
        for frame in 0..<frames {
            let index = Int(cursor)
            let nextIndex = (index + 1) % samples.count
            let input = samples[index] + (samples[nextIndex] - samples[index]) * Float(cursor - Double(index))
            coefficient += (target - coefficient) * 0.003
            firstStage += coefficient * (input - firstStage)
            secondStage += coefficient * (firstStage - secondStage)
            envelope = min(1, max(0, envelope + gainStep))
            destination[frame] = secondStage * envelope
            cursor += playbackStep
            if cursor >= Double(samples.count) { cursor -= Double(samples.count) }
        }
        return noErr
    }

    func renderHandler() -> Audio.GeneratorRenderHandler {
        { @Sendable [self] _, _, frameCount, output in
            render(output, frames: Int(frameCount))
        }
    }
}
