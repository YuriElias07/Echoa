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

    @Test func ambientRoomPlaysAtLaunchAndStaysIdempotent() async {
        let ambient = AmbientRoomPlayer()

        #expect(await ambient.start())
        #expect(await ambient.start())
    }

    @Test func waveTrackVibratesWithoutChangingVolumeAndSettlesWhenOff() {
        let track = WaveTrack()
        track.setProgress(0.3)
        let volume = track.volume
        let rest = track.ball.position

        track.activityTarget = 1
        for _ in 0..<30 { track.animate(deltaTime: 0.033, reduceMotion: false) }
        #expect(track.volume == volume)
        #expect(simd_distance(track.ball.position, rest) > 0.001)

        track.activityTarget = 0
        for _ in 0..<300 { track.animate(deltaTime: 0.033, reduceMotion: false) }
        #expect(simd_distance(track.ball.position, rest) < 0.0001)
    }

    @Test func pinwheelLoopsWindWithMoreReverbThanThePads() throws {
        let layers = AppViewModel().layers
        let pinwheel = try #require(layers.first { $0.id == 3 })
        let pad = try #require(layers.first { $0.id == 0 })

        #expect(pinwheel.playback == .filtered(minimumCutoffHz: 900))
        #expect(pad.playback == .filtered(minimumCutoffHz: 180))
        #expect(pinwheel.reverbLevel > pad.reverbLevel)
    }

    @Test func waveAndPinwheelBypassDelayWhileThePinwheelKeepsItsRoomReverb() throws {
        let layers = AppViewModel().layers
        let pinwheel = try #require(layers.first { $0.id == 3 })

        #expect(pinwheel.echoFeedback == 0)
        #expect(pinwheel.reverbLevel == -3)
        let wave = try #require(layers.first { $0.id == 1 })
        #expect(wave.echoFeedback == 0)
        let otherLayers = layers.filter { $0.id != pinwheel.id && $0.id != wave.id }
        #expect(otherLayers.allSatisfy { $0.echoFeedback > 0 && $0.echoFeedback < 1 })
    }

    @Test func pinwheelTurnsAdjustTheWindInBothDirections() throws {
        let layer = try #require(AppViewModel().layers.first { $0.id == 3 })
        #expect(layer.filename == "windy")
        #expect(layer.fileExtension == "wav")
        #expect(layer.boostFactor == 1)
        let pinwheel = Pinwheel()
        let top: SIMD3<Float> = [0, 0.15, 0]
        let right: SIMD3<Float> = [0.15, 0, 0]
        #expect(abs(pinwheel.turn(from: top, to: right) - 0.5) < 0.001)
        #expect(abs(pinwheel.turn(from: right, to: top) + 0.5) < 0.001)
        #expect(pinwheel.turn(from: .zero, to: top) == 0)
    }

    @Test func volumeDecibelsFollowTheVolumeAndMuteAtZero() {
        var layer = SoundLayer(id: 9, name: "Teste", filename: "teste", initialPosition: [0, 0, 0])
        layer.volume = 0.5
        #expect(abs(layer.volumeDecibels - 20 * log10(0.5)) < 0.0001)

        layer.volume = 0
        #expect(layer.volumeDecibels == -.infinity)
    }

    @Test func reverbNeverOvertakesTheDirectSoundSoSourcesStayLocalizable() {
        #expect(AppViewModel().layers.allSatisfy { $0.reverbLevel <= 0 })
    }

    @Test func ambienceKeepsPlayingThroughTheImmersiveSpace() async {
        let model = AppViewModel()
        await model.startAmbientSound()
        #expect(await model.isAmbientPlaying)

        model.immersiveSpaceState = .open
        #expect(await model.isAmbientPlaying)

        model.immersiveSpaceState = .closed
        #expect(await model.isAmbientPlaying)
    }

    @Test func pinwheelEmitterCarriesItsReverbSend() throws {
        let scene = SpatialScene()
        let pinwheel = try #require(AppViewModel().layers.first { $0.id == 3 })

        let entity = scene.makeLayer(pinwheel)
        let emitter = scene.audioEmitter(for: pinwheel.id, in: entity)
        let audio = try #require(emitter.components[SpatialAudioComponent.self])

        #expect(audio.reverbLevel == pinwheel.reverbLevel)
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
