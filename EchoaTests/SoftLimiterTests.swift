import Testing
@testable import Echoa

struct SoftLimiterTests {
    @Test func quietSoundPassesThroughUntouched() {
        for value in [Float(0), 0.1, -0.3, 0.6, -0.6] {
            #expect(SoftLimiter.process(value) == value)
        }
    }

    @Test func nothingEverGoesPastFullScale() {
        for value in [Float(0.7), 1, 2, 10, 1_000, 1e9, -1, -50, -1e9] {
            #expect(abs(SoftLimiter.process(value)) <= 1)
        }
    }

    @Test func louderInputIsNeverQuieterOutputAndKeepsItsSign() {
        var previous: Float = 0
        for step in 0...400 {
            let input = Float(step) * 0.02
            let output = SoftLimiter.process(input)
            #expect(output >= previous)
            #expect(SoftLimiter.process(-input) == -output)
            previous = output
        }
    }

    @Test func badNumbersBecomeSilenceInsteadOfNoise() {
        #expect(SoftLimiter.process(.nan) == 0)
        #expect(SoftLimiter.process(.infinity) == 0)
        #expect(SoftLimiter.process(-.infinity) == 0)
    }
}
