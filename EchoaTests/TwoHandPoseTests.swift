import RealityKit
import simd
import Testing
@testable import Echoa

@MainActor
struct TwoHandPoseTests {
    @Test func turningAndMovingPreservesScaleAndExistingOrientation() {
        let start = TwoHandPose(left: [-0.1, 0, 0], right: [0.1, 0, 0])
        let end = TwoHandPose(left: [0, -0.2, -0.3], right: [0, 0.2, -0.3])
        let initial = Transform(rotation: simd_quatf(angle: .pi / 2, axis: [0, 1, 0]),
                                translation: [0.4, 1, -1])
        let moved = end.applyingChange(from: start, to: initial)
        #expect(simd_distance(moved.translation, [0.4, 1, -1.3]) < 0.0001)
        #expect(simd_distance(moved.rotation.act([0, 0, 1]), [0, 1, 0]) < 0.0001)
        #expect(moved.scale == initial.scale)
    }

    @Test func indirectPinchesCanTurnInDepthAtTheSameTarget() {
        let start = TwoHandPose(left: .zero, right: .zero, leftHand: .zero, rightHand: [0.3, 0, 0])
        let end = TwoHandPose(left: .zero, right: .zero, leftHand: .zero, rightHand: [0, 0, -0.3])
        let turned = end.applyingChange(from: start, to: Transform())
        #expect(simd_distance(turned.rotation.act([1, 0, 0]), [0, 0, -1]) < 0.0001)
        #expect(turned.translation == .zero)
    }

    @Test func closingAndCrossingHandsDoesNotFlipThePiece() {
        let start = TwoHandPose(left: [-0.1, 0, 0], right: [0.1, 0, 0])
        let close = TwoHandPose(left: [0, 0.2, 0], right: [0, 0.2, 0])
        let crossed = TwoHandPose(left: [0.1, 0.2, 0], right: [-0.1, 0.2, 0])
        let moved = close.applyingChange(from: start, to: Transform())
        let final = crossed.applyingChange(from: close, to: moved)
        #expect(final.translation == [0, 0.2, 0])
        #expect(final.rotation.act([1, 0, 0]) == [1, 0, 0])
    }

    @Test func restoringPositionsResetsRotationOfAllFourPieces() {
        let scene = SpatialScene()
        var layers = AppViewModel().layers
        for index in layers.indices { layers[index].isOn = true }
        let entities = layers.map(scene.makeLayer)
        for entity in entities {
            entity.orientation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1])
        }
        scene.update(layers: layers, resetCount: 1)
        for entity in entities {
            #expect(simd_distance(entity.orientation.act([1, 0, 0]), [1, 0, 0]) < 0.0001)
        }
    }
}
