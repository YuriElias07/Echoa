import AVFAudio
import Foundation
import Testing
@testable import Echoa

struct MotionLoopTests {
    private let sampleRate = 48_000.0
    /// Two seconds, so the 85 ms grains are a small part of the recording.
    private let longRecording: AVAudioFrameCount = 96_000

    @Test func staysSilentUntilSomethingMoves() throws {
        let output = try render(travelled: 0, audible: true, frames: 20_000)

        #expect(output.allSatisfy { $0 == 0 })
    }

    @Test func staysSilentWhenTheLayerIsOff() throws {
        let output = try render(travelled: 1, audible: false, frames: 40_000)

        #expect(output.allSatisfy { $0 == 0 })
    }

    @Test func playsOnlyAsFarAsTheMovementWent() throws {
        // The recording is a ramp from 0 to 1, so the highest value played tells how far it got.
        let tenPercent = try render(travelled: 0.1, audible: true, frames: 300_000).max() ?? 0
        let half = try render(travelled: 0.5, audible: true, frames: 300_000).max() ?? 0

        #expect(tenPercent > 0.05 && tenPercent < 0.2)
        #expect(half > 0.4 && half < 0.6)
    }

    @Test func doesNotRunThroughTheWholeRecordingOnItsOwn() throws {
        let output = try render(travelled: 0.2, audible: true, frames: 600_000)

        #expect((output.max() ?? 0) < 0.3)
        #expect(output.suffix(8_192).allSatisfy { $0 == 0 })
    }

    @Test func movingBitByBitKeepsTheSoundPlayingForward() throws {
        let loop = try makeLoop(length: longRecording)
        loop.setAudible(true)
        var heard: [Float] = []
        for step in 1...20 {
            loop.setTravelled(Double(step) * 0.03)
            heard += try pull(loop, frames: 4_800)
        }

        // 20 small steps add up to 60% of the recording, and it keeps getting further along.
        #expect(abs((heard.max() ?? 0) - 0.6) < 0.1)
        let firstQuarter = heard[0..<24_000].max() ?? 0
        let lastQuarter = heard[72_000..<96_000].max() ?? 0
        #expect(firstQuarter < lastQuarter)
    }

    @Test(arguments: [0.4, 1.0, 2.0, 3.0])
    func thePitchStaysAsRecordedWhateverTheSpeedOfTheMovement(speed: Double) throws {
        let tone = 480.0
        let loop = try makeLoop(length: 480_000, tone: tone)
        loop.setAudible(true)
        var heard: [Float] = []
        // `speed` is how many recordings-per-second of movement; the recording lasts 10 seconds.
        for step in 1...40 {
            loop.setTravelled(Double(step) * 0.025 * speed / 3)
            heard += try pull(loop, frames: 4_800)
        }

        // Count where the sound crosses zero, ignoring the fade-in at the start.
        let settled = Array(heard[24_000...])
        let crossings = zip(settled, settled.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
        let frequency = Double(crossings) / (Double(settled.count) / sampleRate)

        #expect(abs(frequency - tone) < tone * 0.12)
    }

    @Test func echoKeepsRingingAfterTheMovementStopsAndThenFades() throws {
        let loop = try makeLoop(echoFeedback: 0.75)
        loop.setAudible(true)
        loop.setTravelled(0.3)
        _ = try pull(loop, frames: 60_000)

        let tail = try pull(loop, frames: 96_000)

        let early = tail[30_000..<40_000].reduce(Float.zero) { max($0, abs($1)) }
        let late = tail[86_000..<96_000].reduce(Float.zero) { max($0, abs($1)) }
        #expect(early > 0.01)
        #expect(late < early)
    }

    @Test(arguments: [44_100.0, 22_050.0, 96_000.0, 48_000.0])
    func goingAroundManyTimesNeverReadsOutsideTheSamples(sampleRate: Double) throws {
        let loop = try makeLoop(sampleRate: sampleRate)
        loop.setAudible(true)
        loop.setTravelled(6.5)

        let output = try pull(loop, frames: 600_000)

        #expect(output.allSatisfy { $0.isFinite && abs($0) <= 1.01 })
    }

    @Test func aHugeMakeupGainStillNeverClips() throws {
        let loop = try makeLoop(length: longRecording, makeupGain: 1_000)
        loop.setAudible(true)
        loop.setTravelled(0.8)

        let output = try pull(loop, frames: 200_000)

        #expect((output.max() ?? 0) > 0.9)
        #expect(output.allSatisfy { abs($0) <= 1 })
    }

    @Test func synthesizedStringRespondsToMovementAndStopsWithoutAnEchoTail() throws {
        let loop = MotionLoop.softString(makeupGain: 1)
        loop.setAudible(true)
        loop.setTravelled(0.5)
        let playing = try pull(loop, frames: 24_000)
        #expect(playing.contains { abs($0) > 0.001 })

        loop.setTravelled(0.5)
        let stopped = try pull(loop, frames: 10_000)
        #expect(stopped.suffix(1_000).allSatisfy { $0 == 0 })
    }

    private func render(travelled: Double, audible: Bool, frames: Int) throws -> [Float] {
        let loop = try makeLoop(length: longRecording)
        loop.setAudible(audible)
        loop.setTravelled(travelled)
        return try pull(loop, frames: frames)
    }

    /// A rising ramp shows how far into the recording the playhead has got; a tone shows the pitch.
    private func makeLoop(
        echoFeedback: Float = 0,
        sampleRate: Double = 48_000,
        length: AVAudioFrameCount = 16_384,
        tone: Double? = nil,
        makeupGain: Float = 1
    ) throws -> MotionLoop {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: length))
        let samples = try #require(buffer.floatChannelData?[0])
        buffer.frameLength = length
        for index in 0..<Int(length) {
            if let tone {
                samples[index] = Float(sin(2 * .pi * tone * Double(index) / sampleRate))
            } else {
                samples[index] = Float(index + 1) / Float(length)
            }
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        return try MotionLoop(url: url, echoFeedback: echoFeedback, makeupGain: makeupGain)
    }

    private func pull(_ loop: MotionLoop, frames: Int) throws -> [Float] {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let output = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)))
        output.frameLength = AVAudioFrameCount(frames)
        let status = loop.render(output.mutableAudioBufferList, frames: frames)
        try #require(status == 0)
        let samples = try #require(output.floatChannelData?[0])
        return Array(UnsafeBufferPointer(start: samples, count: frames))
    }
}
