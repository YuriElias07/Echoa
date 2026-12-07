import AVFAudio
import Foundation
import Testing
@testable import Echoa

struct FilteredPadLoopTests {
    private let sampleRate = 48_000.0
    private let frameCount: AVAudioFrameCount = 8192

    @Test func openCutoffPreservesInput() throws {
        let source = try tone(frequency: 6_000)
        let output = try render(source, cutoff: 1)
        let inputLevel = try rms(source)
        let outputLevel = try rms(output)

        #expect(abs(outputLevel - inputLevel) < 0.0001)
    }

    @Test func closedCutoffAttenuatesHighsMoreThanLows() throws {
        let lowTone = try tone(frequency: 93.75)
        let highTone = try tone(frequency: 6_000)
        let lowOutput = try render(lowTone, cutoff: 0)
        let highOutput = try render(highTone, cutoff: 0)
        let lowLevel = try rms(lowOutput)
        let highLevel = try rms(highOutput)

        #expect(lowLevel > 0.4)
        #expect(highLevel < lowLevel * 0.1)
    }

    private func tone(frequency: Double) throws -> AVAudioPCMBuffer {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount))
        let samples = try #require(buffer.floatChannelData?[0])
        buffer.frameLength = frameCount
        for index in 0..<Int(frameCount) {
            samples[index] = Float(sin(2 * .pi * Double(index) * frequency / sampleRate))
        }
        return buffer
    }

    private func render(_ source: AVAudioPCMBuffer, cutoff: Float) throws -> AVAudioPCMBuffer {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        try AVAudioFile(forWriting: url, settings: source.format.settings).write(from: source)

        let loop = try FilteredPadLoop(url: url)
        loop.setCutoff(cutoff)
        let output = try #require(AVAudioPCMBuffer(pcmFormat: source.format, frameCapacity: frameCount))
        output.frameLength = frameCount
        let status = loop.render(output.mutableAudioBufferList, frames: Int(frameCount))
        try #require(status == 0)
        return output
    }

    private func rms(_ buffer: AVAudioPCMBuffer) throws -> Float {
        let samples = try #require(buffer.floatChannelData?[0])
        let end = Int(buffer.frameLength)
        // Measure after the filter has settled.
        let range = (end / 2)..<end
        let sum = range.reduce(Float.zero) { $0 + samples[$1] * samples[$1] }
        return sqrt(sum / Float(range.count))
    }
}
