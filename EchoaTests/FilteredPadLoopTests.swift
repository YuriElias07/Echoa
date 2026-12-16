import AVFAudio
import Foundation
import Testing
@testable import Echoa

struct FilteredPadLoopTests {
    private let sampleRate = 48_000.0
    // Long enough for the 100 ms fade-in to finish before the measured half starts.
    private let frameCount: AVAudioFrameCount = 16_384

    @Test func crossfadeMakesTheLoopWrapAtAdjacentSourceFrames() throws {
        let toneBuffer = try tone(frequency: 300)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        try AVAudioFile(forWriting: url, settings: toneBuffer.format.settings).write(from: toneBuffer)
        var mono = try MonoSamples(url: url)
        let seam = mono.samples.count - 480
        let expectedFirst = mono.samples[seam]
        let expectedLast = mono.samples[seam - 1]
        let afterBlend = mono.samples[480]
        mono.blendLoopSeam(seconds: 0.01)
        #expect(mono.samples.count == seam)
        #expect(mono.samples.first == expectedFirst)
        #expect(mono.samples.last == expectedLast)
        #expect(mono.samples[480] == afterBlend)
    }

    @Test func openCutoffPreservesInput() throws {
        // Quiet enough to stay below the limiter, so only the filter is under test.
        let source = try tone(frequency: 6_000, amplitude: 0.5)
        let loop = try makeLoop(source, cutoff: 1)
        loop.setAudible(true)
        let output = try pull(loop, format: source.format, frames: Int(frameCount))
        let inputLevel = try rms(source)
        let outputLevel = try rms(output)

        #expect(abs(outputLevel - inputLevel) < 0.0001)
    }

    @Test func closedCutoffAttenuatesHighsMoreThanLows() throws {
        let lowTone = try tone(frequency: 93.75)
        let highTone = try tone(frequency: 6_000)
        let lowLevel = try rms(try audibleOutput(for: lowTone, cutoff: 0))
        let highLevel = try rms(try audibleOutput(for: highTone, cutoff: 0))

        #expect(lowLevel > 0.4)
        #expect(highLevel < lowLevel * 0.1)
    }

    @Test func staysSilentUntilMadeAudible() throws {
        let source = try tone(frequency: 6_000)
        let loop = try makeLoop(source, cutoff: 1)
        let output = try pull(loop, format: source.format, frames: Int(frameCount))

        #expect(try rms(output) == 0)
    }

    @Test func fadesOutCompletelyAfterBeingMuted() throws {
        let source = try tone(frequency: 6_000)
        let loop = try makeLoop(source, cutoff: 1)
        loop.setAudible(true)
        _ = try pull(loop, format: source.format, frames: Int(frameCount))

        loop.setAudible(false)
        let fadeFrames = FilteredPadLoop.fadeOutMilliseconds * 48
        let tailLength = 8_192
        let output = try pull(loop, format: source.format, frames: fadeFrames + tailLength)

        #expect(try rms(output, from: fadeFrames) == 0)
    }

    @Test func neverClipsEvenWithALoudInputAndABigMakeupGain() throws {
        let source = try tone(frequency: 200)
        let loop = try makeLoop(source, cutoff: 1, makeupGain: 16)
        loop.setAudible(true)
        let output = try pull(loop, format: source.format, frames: Int(frameCount))
        let samples = try #require(output.floatChannelData?[0])
        let peak = (0..<Int(output.frameLength)).reduce(Float.zero) { max($0, abs(samples[$1])) }

        #expect(peak > 0.9)
        #expect(peak <= 1)
    }

    private func tone(frequency: Double, amplitude: Double = 1) throws -> AVAudioPCMBuffer {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount))
        let samples = try #require(buffer.floatChannelData?[0])
        buffer.frameLength = frameCount
        for index in 0..<Int(frameCount) {
            samples[index] = Float(amplitude * sin(2 * .pi * Double(index) * frequency / sampleRate))
        }
        return buffer
    }

    private func makeLoop(_ source: AVAudioPCMBuffer, cutoff: Float, makeupGain: Float = 1) throws -> FilteredPadLoop {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        try AVAudioFile(forWriting: url, settings: source.format.settings).write(from: source)

        let loop = try FilteredPadLoop(url: url, makeupGain: makeupGain)
        loop.setCutoff(cutoff)
        return loop
    }

    private func audibleOutput(for source: AVAudioPCMBuffer, cutoff: Float) throws -> AVAudioPCMBuffer {
        let loop = try makeLoop(source, cutoff: cutoff)
        loop.setAudible(true)
        return try pull(loop, format: source.format, frames: Int(frameCount))
    }

    private func pull(_ loop: FilteredPadLoop, format: AVAudioFormat, frames: Int) throws -> AVAudioPCMBuffer {
        let output = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)))
        output.frameLength = AVAudioFrameCount(frames)
        let status = loop.render(output.mutableAudioBufferList, frames: frames)
        try #require(status == 0)
        return output
    }

    /// Measures from `start` to the end; by default only the second half, after the filter and fade settle.
    private func rms(_ buffer: AVAudioPCMBuffer, from start: Int? = nil) throws -> Float {
        let samples = try #require(buffer.floatChannelData?[0])
        let end = Int(buffer.frameLength)
        let range = (start ?? end / 2)..<end
        let sum = range.reduce(Float.zero) { $0 + samples[$1] * samples[$1] }
        return sqrt(sum / Float(range.count))
    }
}
