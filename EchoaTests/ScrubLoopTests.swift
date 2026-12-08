import AVFAudio
import Foundation
import Testing
@testable import Echoa

struct ScrubLoopTests {
    private let frameCount: AVAudioFrameCount = 16_384

    @Test func playsForwardWhenMovingUp() throws {
        let output = try render(direction: 1, audible: true)

        // After the 50 ms attack the ramp must keep rising.
        #expect(output[6_000] < output[6_100])
        #expect(output[6_000] > 0)
    }

    @Test func playsBackwardsWhenMovingDown() throws {
        let output = try render(direction: -1, audible: true)

        #expect(output[6_000] > output[6_100])
        #expect(output[6_000] > 0)
    }

    @Test func staysSilentWhileTheBallIsStill() throws {
        let output = try render(direction: 0, audible: true)

        #expect(output.allSatisfy { $0 == 0 })
    }

    @Test func staysSilentWhenTheLayerIsOff() throws {
        let output = try render(direction: 1, audible: false)

        #expect(output.allSatisfy { $0 == 0 })
    }

    @Test func fallsQuietAfterTheBallStops() throws {
        let loop = try makeLoop()
        loop.setAudible(true)
        loop.setDirection(1)
        _ = try pull(loop, frames: 8_192)

        loop.setDirection(0)
        let output = try pull(loop, frames: 16_384)

        #expect(output.suffix(4_096).allSatisfy { $0 == 0 })
    }

    @Test func echoKeepsRingingAfterTheBallStopsAndThenFades() throws {
        let loop = try makeLoop(echoFeedback: 0.75)
        loop.setAudible(true)
        loop.setDirection(1)
        _ = try pull(loop, frames: 8_192)

        loop.setDirection(0)
        let tail = try pull(loop, frames: 96_000)

        let early = tail[30_000..<40_000].reduce(Float.zero) { max($0, abs($1)) }
        let late = tail[86_000..<96_000].reduce(Float.zero) { max($0, abs($1)) }
        #expect(early > 0.01)
        #expect(late < early)
    }

    @Test(arguments: [44_100.0, 22_050.0, 96_000.0, 48_000.0])
    func neverReadsOutsideTheSamplesWhateverTheFileRateAndDirection(sampleRate: Double) throws {
        let loop = try makeLoop(sampleRate: sampleRate)
        loop.setAudible(true)

        // Sweep both ways for many loops so the cursor crosses the start and the end again and again.
        for direction in [-1, 1, -1, -1, 1] {
            loop.setDirection(direction)
            let output = try pull(loop, frames: 150_000)
            #expect(output.allSatisfy { $0.isFinite && abs($0) <= 1 })
        }
    }

    private func render(direction: Int, audible: Bool) throws -> [Float] {
        let loop = try makeLoop()
        loop.setAudible(audible)
        loop.setDirection(direction)
        return try pull(loop, frames: Int(frameCount))
    }

    /// A rising ramp makes the playback direction obvious in the output.
    private func makeLoop(echoFeedback: Float = 0, sampleRate: Double = 48_000) throws -> ScrubLoop {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount))
        let samples = try #require(buffer.floatChannelData?[0])
        buffer.frameLength = frameCount
        for index in 0..<Int(frameCount) { samples[index] = Float(index + 1) / Float(frameCount) }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        return try ScrubLoop(url: url, echoFeedback: echoFeedback)
    }

    private func pull(_ loop: ScrubLoop, frames: Int) throws -> [Float] {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let output = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)))
        output.frameLength = AVAudioFrameCount(frames)
        let status = loop.render(output.mutableAudioBufferList, frames: frames)
        try #require(status == 0)
        let samples = try #require(output.floatChannelData?[0])
        return Array(UnsafeBufferPointer(start: samples, count: frames))
    }
}
