import Testing
@testable import Echoa

struct EchoTailTests {
    private let delayFrames = Int(EchoTail.delaySeconds * 48_000)

    @Test func withoutFeedbackTheSoundPassesThroughUntouched() {
        var tail = EchoTail(feedback: 0)

        #expect(tail.process(0.5) == 0.5)
        #expect((0..<delayFrames * 2).allSatisfy { _ in tail.process(0) == 0 })
    }

    @Test func anImpulseRepeatsAndEachRepeatIsQuieter() {
        var tail = EchoTail(feedback: 0.75)
        _ = tail.process(1)

        var peaks: [Float] = []
        for _ in 0..<4 {
            var peak: Float = 0
            for _ in 0..<delayFrames { peak = max(peak, abs(tail.process(0))) }
            peaks.append(peak)
        }

        #expect(peaks[0] > 0.01)
        #expect(peaks[1] < peaks[0])
        #expect(peaks[2] < peaks[1])
        #expect(peaks[3] > 0)
    }

    @Test func moreFeedbackMeansALongerTail() {
        #expect(EchoTail.tailSeconds(feedback: 0) == 0)
        #expect(EchoTail.tailSeconds(feedback: 0.75) > EchoTail.tailSeconds(feedback: 0.5))
        #expect(EchoTail.tailSeconds(feedback: 0.99) <= EchoTail.maxTailSeconds)
    }

    @Test func feedbackNeverRunsAway() {
        var tail = EchoTail(feedback: 5)
        _ = tail.process(1)

        var loudest: Float = 0
        for _ in 0..<delayFrames * 40 { loudest = max(loudest, abs(tail.process(0))) }

        #expect(loudest < 1)
    }

    @Test func aHigherEchoLevelMakesLouderRepeats() {
        func firstRepeatPeak(level: Float) -> Float {
            var tail = EchoTail(feedback: 0.9, level: level)
            _ = tail.process(1)
            var peak: Float = 0
            for _ in 0..<Int(EchoTail.delaySeconds * 48_000) { peak = max(peak, abs(tail.process(0))) }
            return peak
        }

        #expect(firstRepeatPeak(level: 1.4) > firstRepeatPeak(level: 0.7) * 1.9)
    }

    @Test func aBadNumberNeverGetsStuckInTheFeedbackLoop() {
        var tail = EchoTail(feedback: 0.9)
        _ = tail.process(.nan)
        _ = tail.process(.infinity)

        var allFinite = true
        for _ in 0..<delayFrames * 3 { allFinite = allFinite && tail.process(0).isFinite }

        #expect(allFinite)
    }
}
