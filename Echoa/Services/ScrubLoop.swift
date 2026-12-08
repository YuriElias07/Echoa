import AVFAudio
import RealityKit
import Synchronization

/// A sound that plays only while something moves: forward when the direction is positive,
/// backwards when it is negative, silent when it is zero.
nonisolated final class ScrubLoop: AudibleLoop, @unchecked Sendable {
    private static let attackStep: Float = 1 / 2_400
    private static let releaseStep: Float = 1 / 9_600
    private let samples: [Float]
    private let playbackStep: Double
    private let direction = Atomic<Int>(0)
    private let isAudible = Atomic<Bool>(false)
    // Only the generator's render thread accesses these values.
    private var cursor = 0.0
    private var lastDirection = 1.0
    private var envelope: Float = 0
    private var echo: EchoTail

    init(url: URL, echoFeedback: Float = 0, echoLevel: Float = EchoTail.defaultLevel) throws {
        echo = EchoTail(feedback: echoFeedback, level: echoLevel)
        let mono = try MonoSamples(url: url)
        samples = mono.samples
        playbackStep = mono.playbackStep
    }

    func setDirection(_ value: Int) {
        direction.store(max(-1, min(1, value)), ordering: .relaxed)
    }

    func setAudible(_ value: Bool) {
        isAudible.store(value, ordering: .relaxed)
    }

    func render(_ output: UnsafeMutablePointer<AudioBufferList>, frames: Int) -> OSStatus {
        let buffers = UnsafeMutableAudioBufferListPointer(output)
        guard buffers.count == 1, let destination = buffers[0].mData?.assumingMemoryBound(to: Float.self) else {
            return kAudio_ParamError
        }
        let move = direction.load(ordering: .relaxed)
        if move != 0 { lastDirection = Double(move) }
        let isSounding = isAudible.load(ordering: .relaxed) && move != 0
        let count = Double(samples.count)
        for frame in 0..<frames {
            envelope = min(1, max(0, envelope + (isSounding ? Self.attackStep : -Self.releaseStep)))
            var dry: Float = 0
            if envelope > 0 {
                let index = Int(cursor)
                let nextIndex = (index + 1) % samples.count
                let value = samples[index] + (samples[nextIndex] - samples[index]) * Float(cursor - Double(index))
                dry = value * envelope
                cursor += playbackStep * lastDirection
                cursor = cursor.truncatingRemainder(dividingBy: count)
                if cursor < 0 { cursor += count }
                // A tiny negative cursor plus `count` rounds up to exactly `count`, one past the last sample.
                if cursor >= count { cursor = 0 }
            }
            // The echo keeps ringing after the ball stops, until the player itself is stopped.
            destination[frame] = echo.process(dry)
        }
        return noErr
    }

    func renderHandler() -> Audio.GeneratorRenderHandler {
        { @Sendable [self] _, _, frameCount, output in
            render(output, frames: Int(frameCount))
        }
    }
}
