import Foundation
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

    @Test func hauntingLayerIsScrubbedWithMoreReverbThanThePads() throws {
        let layers = AppViewModel().layers
        let haunting = try #require(layers.first { $0.id == 3 })
        let pad = try #require(layers.first { $0.id == 0 })

        #expect(haunting.playback == .scrubbed)
        #expect(pad.playback == .filtered(minimumCutoffHz: 180))
        #expect(haunting.reverbLevel > pad.reverbLevel)
    }

    @Test func everyLayerHasAnEchoTailAndHauntingRingsLongest() throws {
        let layers = AppViewModel().layers
        let haunting = try #require(layers.first { $0.id == 3 })

        #expect(layers.allSatisfy { $0.echoFeedback > 0 && $0.echoFeedback < 1 })
        #expect(layers.allSatisfy { haunting.echoFeedback >= $0.echoFeedback })
        #expect(layers.allSatisfy { haunting.echoLevel >= $0.echoLevel })
        #expect(layers.allSatisfy { haunting.reverbLevel >= $0.reverbLevel })
    }

    @Test func hauntingPlaysAtFourTimesTheAmplitudeOfItsPlainVolume() throws {
        let haunting = try #require(AppViewModel().layers.first { $0.id == 3 })
        var unboosted = haunting
        unboosted.gainBoost = 0

        let ratio = pow(10, (haunting.gainDecibels - unboosted.gainDecibels) / 20)

        #expect(abs(ratio - 4) < 0.01)
    }

    @Test func gainStillFollowsTheVolumeAndMutesAtZero() {
        var layer = SoundLayer(id: 9, name: "Teste", filename: "teste", initialPosition: [0, 0, 0])
        layer.volume = 0.5
        #expect(abs(layer.gainDecibels - 20 * log10(0.5)) < 0.0001)

        layer.volume = 0
        #expect(layer.gainDecibels == -.infinity)
    }

    @Test func reverbNeverOvertakesTheDirectSoundSoSourcesStayLocalizable() {
        #expect(AppViewModel().layers.allSatisfy { $0.reverbLevel <= 0 })
    }

    @Test func ambienceKeepsPlayingThroughTheImmersiveSpace() {
        let model = AppViewModel()
        model.startAmbientSound()
        #expect(model.isAmbientPlaying)

        model.immersiveSpaceState = .open
        #expect(model.isAmbientPlaying)

        model.immersiveSpaceState = .closed
        #expect(model.isAmbientPlaying)
    }

    @Test func layerEntityCarriesItsReverbSend() throws {
        let scene = SpatialScene()
        let haunting = try #require(AppViewModel().layers.first { $0.id == 3 })

        let audio = try #require(scene.makeLayer(haunting).components[SpatialAudioComponent.self])

        #expect(audio.reverbLevel == haunting.reverbLevel)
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
