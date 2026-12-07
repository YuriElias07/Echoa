import RealityKit
import Testing
@testable import Echoa

@MainActor
struct EchoaTests {
    @Test func availableLayerTogglesIndependently() throws {
        let model = AppViewModel()
        let first = try #require(model.layers.indices.first)
        model.layers[first].isAvailable = true
        let id = model.layers[first].id

        model.toggleLayer(id: id)
        #expect(model.layers.filter(\.isOn).map(\.id) == [id])

        model.toggleLayer(id: id)
        #expect(model.layers.filter(\.isOn).isEmpty)
    }

    @Test func unavailableLayerStaysOff() throws {
        let model = AppViewModel()
        let layer = try #require(model.layers.first { !$0.isAvailable })

        model.toggleLayer(id: layer.id)

        #expect(model.layers.filter(\.isOn).isEmpty)
    }

    @Test(arguments: [-0.5, 0.0, 0.4, 1.0, 1.5])
    func soundControlsStayWithinBounds(input: Double) throws {
        var layer = try #require(AppViewModel().layers.first)
        layer.volume = input
        layer.cutoff = Float(input)

        if input < 0 {
            #expect(layer.volume == 0)
            #expect(layer.cutoff == 0)
        } else if input > 1 {
            #expect(layer.volume == 1)
            #expect(layer.cutoff == 1)
        } else {
            #expect(layer.volume == input)
            #expect(layer.cutoff == Float(input))
        }
    }

    @Test func ribbonLengthensAsVolumeIncreases() {
        let minimum = ShimmerRibbon.lengthFraction(forVolume: 0)
        let middle = ShimmerRibbon.lengthFraction(forVolume: 0.5)
        let maximum = ShimmerRibbon.lengthFraction(forVolume: 1)

        #expect(minimum > 0)
        #expect(minimum < middle)
        #expect(middle < maximum)
        #expect(maximum == 1)
    }

    @Test func ringBallMovesWithVolume() throws {
        let rings = GeometricToys.makeRings()
        let ball = try #require(rings.findEntity(named: "orbital-ball"))
        GeometricToys.setRingVolume(0, on: rings)
        let top = ball.position
        GeometricToys.setRingVolume(0.5, on: rings)
        #expect(top.y > 0)
        #expect(abs(ball.position.y + top.y) < 0.001)
    }

    @Test func ringDragRemainsContinuousAcrossTheAngleSeam() {
        let almostBottom = Float.pi - 0.04
        let justPastBottom = -Float.pi + 0.04
        let forward = GeometricToys.volumeChange(from: almostBottom, to: justPastBottom)
        let backward = GeometricToys.volumeChange(from: justPastBottom, to: almostBottom)

        #expect(forward > 0 && forward < 0.02)
        #expect(abs(forward + backward) < 0.0001)
    }

    @Test func ringDragUsesTheObjectsLocalPlane() throws {
        let root = GeometricToys.makeRings()
        root.position = [0.4, 1.26, -1.1]
        root.orientation = simd_quatf(angle: 0.8, axis: [0, 1, 0])
        let diagonal = root.convert(position: [0.14, 0.14, 0], to: nil)
        let angle = try #require(GeometricToys.ringAngle(at: diagonal, relativeTo: root))

        #expect(abs(angle - .pi / 4) < 0.001)
        #expect(GeometricToys.ringAngle(at: root.position, relativeTo: root) == nil)
    }

    @Test func stackPieceRisesWithVolume() throws {
        let stack = GeometricToys.makeStack()
        let piece = try #require(stack.findEntity(named: "lifting-piece"))
        GeometricToys.setStackVolume(0, on: stack)
        let rest = piece.position
        GeometricToys.setStackVolume(1, on: stack)
        #expect(piece.position.y > rest.y)
        GeometricToys.setStackVolume(0, on: stack)
        #expect(piece.position == rest)
    }
}
