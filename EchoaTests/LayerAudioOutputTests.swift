import AVFAudio
import Synchronization
import Testing
@testable import Echoa

struct LayerAudioOutputTests {
    /// Re-enters once to model the second engine requesting samples before the first returns.
    private nonisolated final class OverlappingLoop: AudibleLoop {
        let next = Mutex<LayerAudioOutput?>(nil)

        func setAudible(_ value: Bool) {}

        func render(_ output: UnsafeMutablePointer<AudioBufferList>, frames: Int, ceiling: Float) -> OSStatus {
            let other = next.withLock { renderer in
                defer { renderer = nil }
                return renderer
            }
            return other?.render(output, frames: frames) ?? kAudio_ParamError
        }
    }

    @Test func overlappingCallbackProducesSilence() throws {
        let loop = OverlappingLoop()
        let output = LayerAudioOutput(loop)
        loop.next.withLock { $0 = output }
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 64))
        buffer.frameLength = 64
        let samples = try #require(buffer.floatChannelData?[0])
        samples.update(repeating: 1, count: 64)
        #expect(output.render(buffer.mutableAudioBufferList, frames: 64) == noErr)
        #expect((0..<64).allSatisfy { samples[$0] == 0 })
    }

    @MainActor
    @Test func fourLoudLayersAndTheirEchoesHaveMixHeadroom() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512))
        buffer.frameLength = 512
        let samples = try #require(buffer.floatChannelData?[0])
        let outputs = try AppViewModel().layers.map { layer -> LayerAudioOutput in
            func recordingURL() throws -> URL {
                try #require(Bundle.main.url(forResource: layer.filename, withExtension: layer.fileExtension))
            }
            let loop: any AudibleLoop
            switch layer.playback {
            case .filtered(let cutoff):
                loop = try FilteredPadLoop(
                    url: recordingURL(), minimumCutoffHz: cutoff, crossfadeSeconds: layer.loopCrossfadeSeconds,
                    echoFeedback: layer.echoFeedback, echoLevel: layer.echoLevel, makeupGain: 100
                )
            case .followsMovement:
                let arc = try MotionLoop(url: recordingURL(), makeupGain: 100)
                arc.setTravelled(.nan)
                arc.setTravelled(2)
                loop = arc
            case .softString:
                loop = MotionLoop.softString(makeupGain: 100)
            }
            loop.setAudible(true)
            return LayerAudioOutput(loop)
        }

        var peak: Float = 0
        for block in 0..<220 {
            var sum = [Float](repeating: 0, count: 512)
            for output in outputs {
                (output.loop as? MotionLoop)?.setTravelled(Double(block + 1) * 0.02)
                try #require(output.render(buffer.mutableAudioBufferList, frames: sum.count) == noErr)
                for index in sum.indices { sum[index] += abs(samples[index]) }
            }
            let finite = sum.allSatisfy(\.isFinite)
            try #require(finite)
            peak = max(peak, sum.max() ?? 0)
        }
        #expect(peak > 0.1)
        #expect(peak <= 0.600_001)

        samples.update(repeating: 1, count: 512)
        let first = try #require(outputs.first)
        #expect(first.render(buffer.mutableAudioBufferList, frames: 513) == kAudio_ParamError)
        #expect((0..<512).allSatisfy { samples[$0] == 0 })
    }
}
