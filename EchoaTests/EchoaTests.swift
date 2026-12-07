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

    @Test func shimmerUnwindsAsVolumeIncreases() {
        let minimum = ShimmerRibbon.lengthFraction(forVolume: 0)
        let middle = ShimmerRibbon.lengthFraction(forVolume: 0.5)
        let maximum = ShimmerRibbon.lengthFraction(forVolume: 1)

        #expect(minimum > 0)
        #expect(minimum < middle)
        #expect(middle < maximum)
        #expect(maximum == 1)
    }

    @Test func arpeggiatorBallReflectsVolumeAndStaysOnTheBar() {
        let arpeggiator = ArpeggiatorBalance(volume: 0)
        let left = arpeggiator.ball.position.x
        arpeggiator.setVolume(0.5)
        let center = arpeggiator.ball.position.x
        arpeggiator.setVolume(1)
        let right = arpeggiator.ball.position.x
        arpeggiator.setVolume(0.5)

        #expect(left < center)
        #expect(center < right)
        #expect(center == 0)
        #expect(arpeggiator.ball.position.x == center)
    }
}
