import AVFAudio
import Synchronization

/// Plays a recording or a synthesized soft string as an object moves.
nonisolated final class MotionLoop: AudibleLoop, @unchecked Sendable {
    private static let attackStep: Float = 1 / 2_400
    private static let releaseStep: Float = 1 / 9_600
    private static let stringReleaseStep: Float = 1 / 4_800
    /// Keep the note steady across small gaps in hand tracking (75 ms at 48 kHz).
    private static let stringHoldFrames = 3_600
    /// The playhead closes the gap to the movement over about 100 ms, which smooths out the hand's small steps.
    private static let catchUpFrames = 4_800.0
    /// The playhead can move at most this many times faster than the recording.
    private static let maxSpeed = 3.0
    /// Below this speed (1 is the recording's own speed) the sound is faded out instead of crawling.
    private static let minimumSpeed = 0.05
    /// About 85 ms per grain, with a new one every half grain, so the windows add up to a steady level.
    private static let grainLength = 4_096
    private static let grainHop = 2_048

    private struct Grain {
        var start = 0.0
        var age = Self.finished
        static let finished = MotionLoop.grainLength
    }

    private enum Timbre {
        case recording([Float], Double)
        case softString
    }
    private let timbre: Timbre
    private let playbackStep: Double
    private let travelled = Atomic<Double>(0)
    private let isAudible = Atomic<Bool>(false)
    private let window: [Float]
    private let makeupGain: Float
    // Only the generator's render thread accesses these values.
    private var position = 0.0
    private var grainA = Grain()
    private var grainB = Grain()
    private var hopCounter = 0
    private var envelope: Float = 0
    private var phase = 0.0
    private var bowPhase = 0.0
    private var lastStringTravel = 0.0
    private var stringHoldRemaining = 0
    private var echo: EchoTail

    init(
        url: URL,
        echoFeedback: Float = 0,
        echoLevel: Float = EchoTail.defaultLevel,
        makeupGain: Float = 1
    ) throws {
        self.makeupGain = makeupGain
        echo = EchoTail(feedback: echoFeedback, level: echoLevel)
        let mono = try MonoSamples(url: url)
        timbre = .recording(mono.samples, mono.playbackStep)
        playbackStep = mono.playbackStep
        window = (0..<Self.grainLength).map { 0.5 * (1 - cos(2 * .pi * Float($0) / Float(Self.grainLength))) }
    }

    private init(makeupGain: Float) {
        self.makeupGain = makeupGain
        timbre = .softString
        playbackStep = 1
        echo = EchoTail(feedback: 0)
        window = []
    }

    static func softString(makeupGain: Float) -> MotionLoop { MotionLoop(makeupGain: makeupGain) }

    /// How far the sound should have played, as a fraction of the recording. It only ever grows:
    /// 1 means once through, 2.5 means two and a half times through.
    func setTravelled(_ fraction: Double) {
        guard fraction.isFinite, fraction >= 0 else { return }
        travelled.store(fraction, ordering: .relaxed)
    }

    func setAudible(_ value: Bool) {
        isAudible.store(value, ordering: .relaxed)
    }

    func render(_ output: UnsafeMutablePointer<AudioBufferList>, frames: Int, ceiling: Float = 1) -> OSStatus {
        let buffers = UnsafeMutableAudioBufferListPointer(output)
        guard buffers.count == 1, let destination = buffers[0].mData?.assumingMemoryBound(to: Float.self) else {
            return kAudio_ParamError
        }
        let audible = isAudible.load(ordering: .relaxed)
        let amountTravelled = travelled.load(ordering: .relaxed)
        guard case .recording(let samples, _) = timbre else {
            renderString(into: destination, frames: frames, travel: amountTravelled, audible: audible, ceiling: ceiling)
            return noErr
        }
        let count = Double(samples.count)
        let last = samples.count - 1
        let target = amountTravelled * count
        for frame in 0..<frames {
            let remaining = target - position
            var speed = 0.0
            if remaining > 1 {
                speed = min(remaining / Self.catchUpFrames, Self.maxSpeed) * playbackStep
            } else {
                position = target
            }
            let isSounding = audible && speed >= Self.minimumSpeed * playbackStep
            envelope = min(1, max(0, envelope + (isSounding ? Self.attackStep : -Self.releaseStep)))
            if hopCounter == 0 {
                let start = position.truncatingRemainder(dividingBy: count)
                // The older grain is nearly done, so the free slot is the one to start the next grain in.
                if grainA.age >= Self.grainLength {
                    grainA = Grain(start: start, age: 0)
                } else {
                    grainB = Grain(start: start, age: 0)
                }
            }
            hopCounter = (hopCounter + 1) % Self.grainHop
            let wantsSample = envelope > 0
            let older = advance(&grainA, count: count, last: last, wantsSample: wantsSample)
            let newer = advance(&grainB, count: count, last: last, wantsSample: wantsSample)
            let sample = (older + newer) * envelope
            position += speed
            destination[frame] = SoftLimiter.process(echo.process(sample) * makeupGain, ceiling: ceiling)
        }
        return noErr
    }

    /// One sample of a grain: the recording at its own speed from where the grain started, faded in and out.
    private func advance(_ grain: inout Grain, count: Double, last: Int, wantsSample: Bool) -> Float {
        guard grain.age < Self.grainLength else { return 0 }
        defer { grain.age += 1 }
        guard wantsSample else { return 0 }
        guard case .recording(let samples, _) = timbre else { return 0 }
        let wrapped = (grain.start + Double(grain.age) * playbackStep).truncatingRemainder(dividingBy: count)
        let index = min(Int(wrapped), last)
        let nextIndex = (index + 1) % samples.count
        let value = samples[index] + (samples[nextIndex] - samples[index]) * Float(wrapped - Double(index))
        return value * window[grain.age]
    }

    private func renderString(
        into destination: UnsafeMutablePointer<Float>, frames: Int, travel: Double, audible: Bool, ceiling: Float
    ) {
        if !audible || travel < lastStringTravel {
            stringHoldRemaining = 0
        } else if travel > lastStringTravel {
            stringHoldRemaining = Self.stringHoldFrames
        }
        lastStringTravel = travel

        let pitch = 440.0 * pow(2, 3.0 / 12.0)
        let phaseStep = 2 * Double.pi * pitch / 48_000
        let bowStep = 2 * Double.pi * 4.1 / 48_000
        for frame in 0..<frames {
            let isSounding = stringHoldRemaining > 0
            if isSounding { stringHoldRemaining -= 1 }
            envelope = min(1, max(0, envelope + (isSounding ? Self.attackStep : -Self.stringReleaseStep)))
            guard envelope > 0 else {
                destination[frame] = 0
                continue
            }
            phase += phaseStep
            bowPhase += bowStep
            let bow = 0.5 + 0.5 * sin(bowPhase)
            let warmth = sin(phase) + (0.27 + 0.08 * bow) * sin(2 * phase) + 0.10 * sin(3 * phase)
            let sample = Float(warmth * 0.22) * envelope * makeupGain
            destination[frame] = SoftLimiter.process(sample, ceiling: ceiling)
        }
    }
}
