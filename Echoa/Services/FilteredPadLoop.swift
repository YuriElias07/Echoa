import AVFAudio
import RealityKit
import Synchronization

/// A mono loop rendered as a point source by RealityKit.
nonisolated final class FilteredPadLoop: @unchecked Sendable {
    private let samples: [Float]
    private let playbackStep: Double
    private let cutoff = Atomic<Float>(1)
    // Only the generator's render thread accesses these values.
    private var cursor = 0.0
    private var firstStage: Float = 0
    private var secondStage: Float = 0
    private var coefficient: Float = 1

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

    func setCutoff(_ value: Float) {
        let frequency = 180 * powf(18_000 / 180, value)
        cutoff.store(value >= 1 ? 1 : 1 - expf(-2 * .pi * frequency / 48_000), ordering: .relaxed)
    }

    func render(_ output: UnsafeMutablePointer<AudioBufferList>, frames: Int) -> OSStatus {
        let buffers = UnsafeMutableAudioBufferListPointer(output)
        guard buffers.count == 1, let destination = buffers[0].mData?.assumingMemoryBound(to: Float.self) else {
            return kAudio_ParamError
        }
        let target = cutoff.load(ordering: .relaxed)
        for frame in 0..<frames {
            let index = Int(cursor)
            let nextIndex = (index + 1) % samples.count
            let input = samples[index] + (samples[nextIndex] - samples[index]) * Float(cursor - Double(index))
            coefficient += (target - coefficient) * 0.003
            firstStage += coefficient * (input - firstStage)
            secondStage += coefficient * (firstStage - secondStage)
            destination[frame] = secondStage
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
