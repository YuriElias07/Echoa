import OSLog
import RealityKit
import SwiftUI

@MainActor
@Observable
final class AppViewModel {
    let immersiveSpaceID = "ImmersiveSpace"
    enum ImmersiveSpaceState { case closed, inTransition, open }
    var immersiveSpaceState = ImmersiveSpaceState.closed
    @ObservationIgnored private var pendingFocusHandoff: UUID?
    private let logger = Logger(subsystem: "Echoa", category: "AudioHandoff")
    private let ambient = AmbientRoomPlayer()

    @ObservationIgnored private weak var roomScene: SpatialScene?
    private(set) var focusPlayer: FocusPlayer?
    private(set) var focusPaused = false
    private(set) var roomReady = false
    private(set) var savedTransforms: [Int: Transform] = [:]
    private(set) var savedWaveProgress: Float?
    var playbackError: String?

    var layers: [SoundLayer] = [
        SoundLayer(
            id: 0,
            name: "Gangorra",
            filename: "pad-continuo",
            initialPosition: [-0.36, -0.38, -1.50],
            reverbLevel: 0,
            echoFeedback: 0.5,
            gainBoost: 12.04,
            outputScale: 0.71
        ),
        SoundLayer(
            id: 1,
            name: "Onda",
            filename: "oceans",
            initialPosition: [0.36, -0.38, -1.54],
            fileExtension: "mp3",
            reverbLevel: 0,
            volume: 0.5,
            gainBoost: 0
        ),
        SoundLayer(
            id: 2,
            name: "Disco",
            filename: "pad-reverse",
            initialPosition: [-0.36, 0.18, -1.58],
            reverbLevel: 0,
            echoFeedback: 0.5,
            volume: 0.5,
            gainBoost: -6.02
        ),
        SoundLayer(
            id: 3,
            name: "Catavento",
            filename: "windy",
            initialPosition: [0.36, 0.18, -1.58],
            playback: .filtered(minimumCutoffHz: 900),
            loopCrossfadeSeconds: 1,
            reverbLevel: 0,
            cutoff: 0.65
        )
    ]
    func startAmbientSound() async {
        if !focusPaused { await ambient.start() }
    }

    func roomDidLoad(_ scene: SpatialScene) async {
        pendingFocusHandoff = nil
        if let focusPlayer { await focusPlayer.pause() }
        guard !Task.isCancelled else { return }
        focusPlayer = nil
        if focusPaused {
            await ambient.start()
            guard !Task.isCancelled else { return }
        }
        focusPaused = false
        savedTransforms.removeAll()
        savedWaveProgress = nil
        roomScene = scene
        roomReady = true
        scene.audio.resume(with: layers)
    }

    func roomDidClose() {
        roomReady = false
        roomScene = nil
        if pendingFocusHandoff == nil && focusPlayer == nil {
            for index in layers.indices {
                layers[index].isOn = false
                layers[index].isAvailable = false
            }
        }
        immersiveSpaceState = .closed
    }

    func continueListening(dismissingRoom dismissRoom: @MainActor () async -> Void) async -> Bool {
        guard roomReady, pendingFocusHandoff == nil, focusPlayer == nil, let scene = roomScene else { return false }
        savedTransforms = scene.entities.mapValues(\.transform)
        let positions = savedTransforms.mapValues(\.translation)
        let tracks = scene.audio.focusTracks(for: layers, positions: positions,
                                             listenerPosition: scene.listenerPosition)
        savedWaveProgress = scene.waveTrack?.progress
        let request = UUID()
        pendingFocusHandoff = request
        roomReady = false
        immersiveSpaceState = .inTransition
        logger.notice("Closing room before stereo playback, tracks=\(tracks.count)")
        scene.audio.suspend()
        await dismissRoom()
        guard pendingFocusHandoff == request else { return false }
        defer { if pendingFocusHandoff == request { pendingFocusHandoff = nil } }
        guard !Task.isCancelled else { return false }
        do {
            let player = try await FocusPlayer(tracks: tracks)
            guard pendingFocusHandoff == request, !Task.isCancelled else { return false }
            try await player.play()
            guard pendingFocusHandoff == request, !Task.isCancelled else {
                await player.pause()
                return false
            }
            focusPlayer = player
            focusPaused = false
            logger.notice("Stereo playback started after room dismissal")
            return true
        } catch {
            logger.error("Stereo handoff failed: \(error.localizedDescription, privacy: .public)")
            playbackError = "Não foi possível continuar ouvindo fora do cenário. Tente novamente."
            return false
        }
    }

    func toggleFocusPlayback() async {
        guard let focusPlayer else { return }
        if focusPaused {
            focusPaused = false
            do {
                try await focusPlayer.play()
                guard self.focusPlayer === focusPlayer, !focusPaused else { return }
                await ambient.start()
            } catch {
                guard self.focusPlayer === focusPlayer else { return }
                focusPaused = true
                playbackError = "Não foi possível retomar o áudio. Tente novamente."
            }
        } else {
            await pauseFocusPlayback()
        }
    }

    func pauseFocusPlayback() async {
        pendingFocusHandoff = nil
        guard let focusPlayer, !focusPaused else { return }
        focusPaused = true
        await focusPlayer.pause()
        if focusPaused { await ambient.pause() }
    }

    var isAmbientPlaying: Bool { get async { await ambient.isPlaying } }
    func restorePositions() { resetCount += 1 }

    func indexOfLayer(id: Int) -> Int? {
        layers.firstIndex { $0.id == id }
    }

    func toggleLayer(id: Int) {
        guard let index = indexOfLayer(id: id),
            layers[index].isAvailable
        else { return }
        layers[index].isOn.toggle()
    }

    private(set) var resetCount = 0
}
