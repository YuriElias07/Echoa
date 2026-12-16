import RealityKit
import Testing
@testable import Echoa

@MainActor
struct FocusPlaybackTests {
    @Test func switchingFourLayersRapidlyThenLeavingKeepsTheLastSelection() async throws {
        let model = AppViewModel()
        let scene = SpatialScene()
        for index in model.layers.indices {
            model.layers[index].volume = 0
            let layer = model.layers[index]
            let entity = scene.makeLayer(layer)
            let emitter = scene.audioEmitter(for: layer.id, in: entity)
            try #require(await scene.audio.prepare(layer: layer, on: emitter))
        }
        await model.roomDidLoad(scene)

        for step in 0..<24 {
            for index in model.layers.indices {
                model.layers[index].isOn = step.isMultiple(of: 2) || index.isMultiple(of: 2)
                scene.audio.update(model.layers[index])
                scene.audio.update(model.layers[index])
            }
            await Task.yield()
        }
        let started = await model.continueListening { model.roomDidClose() }
        try #require(started)
        #expect(model.focusPlayer?.tracks.map(\.layer.id) == [0, 2])
        await model.pauseFocusPlayback()
    }

    @Test func leavingBeforeTheRoomLoadsDoesNotStartFocusAudio() async {
        let model = AppViewModel()
        let started = await model.continueListening { Issue.record("Unexpected dismissal") }
        #expect(!started)
        #expect(model.focusPlayer == nil)
    }

    @Test func focusKeepsTheEnabledMixAndCanPauseResumeAndReturn() async throws {
        let model = AppViewModel()
        let scene = SpatialScene()
        let index = try #require(model.indexOfLayer(id: 0))
        model.layers[index].volume = 0.35
        model.layers[index].cutoff = 0.42
        let layer = model.layers[index]
        let entity = scene.makeLayer(layer)
        entity.position = [0.3, 1, -1.5]
        model.layers[index].isAvailable = await scene.audio.prepare(layer: layer, on: entity)
        model.toggleLayer(id: layer.id)
        await model.roomDidLoad(scene)
        let started = await model.continueListening {
            #expect(model.focusPlayer == nil)
            #expect(!model.roomReady)
            model.roomDidClose()
        }
        try #require(started)

        let player = try #require(model.focusPlayer)
        #expect(player.tracks.map(\.layer.id) == [layer.id])
        let track = try #require(player.tracks.first)
        #expect(track.layer.volume == 0.35)
        #expect(track.layer.cutoff == 0.42)
        #expect(track.position == entity.position)
        let listener: SIMD3<Float> = [4, 1, 2]
        func outputVolume(at offset: SIMD3<Float>, volume: Double) -> Float {
            var layer = track.layer
            layer.volume = volume
            return FocusPlayer.Track(output: track.output, layer: layer, position: listener + offset,
                                     listenerPosition: listener).outputVolume
        }
        #expect(outputVolume(at: [0, 0, -2], volume: 0.5) == 0.25)
        #expect(outputVolume(at: [0, 4, 0], volume: 0.5) == 0.125)
        #expect(outputVolume(at: .zero, volume: 0.5) == 0.5)
        #expect(outputVolume(at: [0, 0, -2], volume: 0) == 0)

        await model.toggleFocusPlayback()
        #expect(model.focusPaused)
        #expect(await !model.isAmbientPlaying)
        await model.toggleFocusPlayback()
        #expect(!model.focusPaused)
        #expect(await model.isAmbientPlaying)

        let restored = SpatialScene()
        let newEntity = restored.makeLayer(track.layer)
        #expect(await restored.audio.prepare(layer: track.layer, on: newEntity, reusing: track.output))
        await model.roomDidLoad(restored)
        #expect(model.focusPlayer == nil)
        #expect(model.layers[index].isOn)
        let restoredTracks = restored.audio.focusTracks(for: model.layers, positions: [:], listenerPosition: listener)
        #expect(restoredTracks.first?.output === track.output)
        restored.audio.suspend()
    }
}
