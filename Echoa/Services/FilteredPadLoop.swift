import AVFAudio
import RealityKit
import Synchronization

/// A mono loop rendered as a point source by RealityKit.
nonisolated final class FilteredPadLoop: AudibleLoop, @unchecked Sendable {
    static let fadeOutMilliseconds = 1_000
    private let samples: [Float]
    private let playbackStep: Double
    private let minimumCutoffHz: Float
    private let makeupGain: Float
    private let cutoff = Atomic<Float>(1)
    private let isAudible = Atomic<Bool>(false)
    // Only the generator's render thread accesses these values.
    private var cursor = 0.0
    private var firstStage: Float = 0
    private var secondStage: Float = 0
    private var coefficient: Float = 1
    private var envelope: Float = 0
    private var echo: EchoTail

    init(
        url: URL,
        minimumCutoffHz: Float = 180,
        echoFeedback: Float = 0,
        echoLevel: Float = EchoTail.defaultLevel,
        makeupGain: Float = 1
    ) throws {
        self.makeupGain = makeupGain
        self.minimumCutoffHz = minimumCutoffHz
        echo = EchoTail(feedback: echoFeedback, level: echoLevel)
        let mono = try MonoSamples(url: url)
        samples = mono.samples
        playbackStep = mono.playbackStep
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
            destination[frame] = SoftLimiter.process(echo.process(secondStage * envelope) * makeupGain)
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
