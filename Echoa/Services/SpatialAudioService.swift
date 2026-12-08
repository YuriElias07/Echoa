import Foundation
import RealityKit

@MainActor
final class SpatialAudioService {
    private var layers: [Int: (loop: any AudibleLoop, player: AudioGeneratorController)] = [:]
    private var pendingStops: [Int: Task<Void, Never>] = [:]
    private var appliedGains: [Int: Double] = [:]
    func prepare(layer: SoundLayer, on entity: Entity) async -> Bool {
        guard let url = Bundle.main.url(forResource: layer.filename, withExtension: layer.fileExtension) else {
            return false
        }
        do {
            let loop: any AudibleLoop = try await Task.detached {
                switch layer.playback {
                case .filtered(let minimumCutoffHz):
                    try FilteredPadLoop(
                        url: url, minimumCutoffHz: minimumCutoffHz,
                        echoFeedback: layer.echoFeedback, echoLevel: layer.echoLevel, makeupGain: layer.boostFactor
                    )
                case .followsMovement:
                    try MotionLoop(
                        url: url, echoFeedback: layer.echoFeedback,
                        echoLevel: layer.echoLevel, makeupGain: layer.boostFactor
                    )
                }
            }.value
            let player = try entity.prepareAudio(configuration: .init(), loop.renderHandler())
            pendingStops.removeValue(forKey: layer.id)?.cancel()
            layers[layer.id]?.player.stop()
            layers[layer.id] = (loop, player)
            appliedGains[layer.id] = nil
            return true
        } catch {
            return false
        }
    }

    func update(_ layer: SoundLayer) {
        guard let (loop, player) = layers[layer.id] else { return }
        (loop as? FilteredPadLoop)?.setCutoff(layer.cutoff)
        loop.setAudible(layer.isOn)
        if appliedGains[layer.id] != layer.volumeDecibels {
            player.gain = layer.volumeDecibels
            appliedGains[layer.id] = layer.volumeDecibels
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
