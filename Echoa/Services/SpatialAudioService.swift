import Foundation
import OSLog
import RealityKit

@MainActor
final class SpatialAudioService {
    private struct Source {
        let loop: any AudibleLoop
        let player: AudioGeneratorController
        var volume: Double?
        var cutoff: Float?
    }

    private let logger = Logger(subsystem: "Echoa", category: "SpatialAudio")
    private var layers: [Int: Source] = [:]
    private var pendingStops: [Int: Task<Void, Never>] = [:]

    func prepare(layer: SoundLayer, on entity: Entity) async -> Bool {
        guard let url = Bundle.main.url(forResource: layer.filename, withExtension: layer.fileExtension) else {
            logger.error("Áudio ausente no bundle: \(layer.filename, privacy: .public)")
            return false
        }
        do {
            let makeupGain = layer.boostFactor
            let loop: any AudibleLoop = try await Task.detached {
                switch layer.playback {
                case .filtered(let minimumCutoffHz):
                    try FilteredPadLoop(
                        url: url, minimumCutoffHz: minimumCutoffHz,
                        echoFeedback: layer.echoFeedback, echoLevel: layer.echoLevel, makeupGain: makeupGain
                    )
                case .followsMovement:
                    try MotionLoop(
                        url: url, echoFeedback: layer.echoFeedback,
                        echoLevel: layer.echoLevel, makeupGain: makeupGain
                    )
                }
            }.value
            let player = try entity.prepareAudio(configuration: .init(), loop.renderHandler())
            pendingStops.removeValue(forKey: layer.id)?.cancel()
            layers[layer.id]?.player.stop()
            layers[layer.id] = Source(loop: loop, player: player)
            return true
        } catch {
            logger.error("Falha ao preparar \(layer.filename, privacy: .public): \(error.localizedDescription)")
            return false
        }
    }

    func update(_ layer: SoundLayer) {
        guard let source = layers[layer.id] else { return }
        let player = source.player
        if source.cutoff != layer.cutoff, let filtered = source.loop as? FilteredPadLoop {
            filtered.setCutoff(layer.cutoff)
            layers[layer.id]?.cutoff = layer.cutoff
        }
        source.loop.setAudible(layer.isOn)
        if source.volume != layer.volume {
            player.gain = layer.volumeDecibels
            layers[layer.id]?.volume = layer.volume
        }
        if layer.isOn {
            pendingStops.removeValue(forKey: layer.id)?.cancel()
            if !player.isPlaying { player.play() }
        } else if player.isPlaying, pendingStops[layer.id] == nil {
            let id = layer.id
            // Stopping the player cuts the echo, so wait for the fade and for the tail to die out.
            let tailMilliseconds = Int(EchoTail.tailSeconds(feedback: layer.echoFeedback) * 1_000)
            let stopDelay = FilteredPadLoop.fadeOutMilliseconds + 100 + tailMilliseconds
            pendingStops[id] = Task { [weak self, weak player] in
                try? await Task.sleep(for: .milliseconds(stopDelay))
                guard !Task.isCancelled else { return }
                player?.stop()
                self?.pendingStops[id] = nil
            }
        }
    }

    /// Tells a sound that follows a movement how far that movement has gone, as a fraction of the sound.
    func setTravelled(_ fraction: Double, layerID: Int) {
        (layers[layerID]?.loop as? MotionLoop)?.setTravelled(fraction)
    }
}
