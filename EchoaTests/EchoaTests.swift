import RealityKit
import simd
import Testing
@testable import Echoa

@MainActor
struct EchoaTests {
    @Test func layersStartSilentAndToggleIndependently() throws {
        let model = AppViewModel()
        let first = try #require(model.layers.indices.first)
        model.layers[first].isAvailable = true
        let id = model.layers[first].id
        #expect(model.layers.allSatisfy { !$0.isOn })

        model.toggleLayer(id: id)
        #expect(model.layers.filter(\.isOn).map(\.id) == [id])

        model.toggleLayer(id: id)
        #expect(model.layers.allSatisfy { !$0.isOn })
    }

    @Test func ambientRoomPlaysAtLaunchAndStaysIdempotent() {
        let ambient = AmbientRoomPlayer()

        #expect(ambient.start())
        #expect(ambient.start())
    }

    @Test func waveTrackVibratesWithoutChangingCutoffAndSettlesWhenOff() {
        let track = WaveTrack()
        track.setProgress(0.3)
        let cutoff = track.cutoff
        let rest = track.ball.position

        track.activityTarget = 1
        for _ in 0..<30 { track.animate(deltaTime: 0.033, reduceMotion: false) }
        #expect(track.cutoff == cutoff)
        #expect(simd_distance(track.ball.position, rest) > 0.001)

        track.activityTarget = 0
        for _ in 0..<300 { track.animate(deltaTime: 0.033, reduceMotion: false) }
        #expect(simd_distance(track.ball.position, rest) < 0.0001)
    }

    @Test func unavailableLayerKeepsItsState() throws {
        let model = AppViewModel()
        let layer = try #require(model.layers.first { !$0.isAvailable })

        model.toggleLayer(id: layer.id)

        #expect(model.layers.first { $0.id == layer.id }?.isOn == layer.isOn)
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

}
