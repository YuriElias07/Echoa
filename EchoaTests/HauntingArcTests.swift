import RealityKit
import Testing
import simd
@testable import Echoa

@MainActor
struct HauntingArcTests {
    @Test func slidingTheBallEitherWayAddsToTheTravel() {
        let rising = HauntingArc()
        rising.setProgress(0.6)
        #expect(rising.travelled > 0)

        let falling = HauntingArc()
        falling.setProgress(0.4)
        #expect(falling.travelled > 0)
    }

    @Test func goingAcrossTheWholeArcIsOnePass() {
        let arc = HauntingArc()
        arc.setProgress(0.08)
        let start = arc.travelled

        arc.setProgress(0.88)

        #expect(abs((arc.travelled - start) - 1) < 0.001)
    }

    @Test func goingThereAndBackCountsBothWays() {
        let arc = HauntingArc()
        arc.setProgress(0.08)
        let start = arc.travelled

        arc.setProgress(0.88)
        arc.setProgress(0.08)

        #expect(abs((arc.travelled - start) - 2) < 0.001)
    }

    @Test func handJitterDoesNotAddTravel() {
        let arc = HauntingArc()

        arc.setProgress(0.5005)
        arc.setProgress(0.4995)

        #expect(arc.travelled == 0)
    }

    @Test func ballStaysWithinTheArcAndFollowsThePinch() {
        let arc = HauntingArc()
        arc.setProgress(0.5)
        let middle = arc.progress(at: [0.12, 0.025, 0])

        #expect(abs(middle - 0.5) < 0.03)
        #expect(arc.progress(at: [0, -2, 0]) == 0.08)
        #expect(arc.progress(at: [0, 2, 0]) == 0.88)
    }

    @Test func theBallTravelsFasterThanTheHand() {
        let arc = HauntingArc()
        // Two spots on the arc, a tenth of its length apart (at 40% and 50% along it).
        let lower: SIMD3<Float> = [0.1248, -0.0488, 0]
        let upper: SIMD3<Float> = [0.12, 0.02, 0]
        let handTravel = arc.progress(at: upper) - arc.progress(at: lower)

        let ball = arc.progress(dragging: lower, to: upper, from: 0.4)

        #expect(abs(handTravel - 0.1) < 0.02)
        #expect(abs((ball - 0.4) - handTravel * HauntingArc.dragGain) < 0.03)
    }

    @Test func draggingNeverPushesTheBallOffTheArc() {
        let arc = HauntingArc()

        #expect(arc.progress(dragging: [0, -0.3, 0], to: [0, 0.3, 0], from: 0.8) == 0.88)
        #expect(arc.progress(dragging: [0, 0.3, 0], to: [0, -0.3, 0], from: 0.2) == 0.08)
    }
}
