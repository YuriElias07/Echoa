import Foundation
import RealityKit

@MainActor
final class SpatialAudioService {
    private var layers: [Int: (loop: any AudibleLoop, player: AudioGeneratorController)] = [:]
    private var pendingStops: [Int: Task<Void, Never>] = [:]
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
                        echoFeedback: layer.echoFeedback, echoLevel: layer.echoLevel
                    )
                case .scrubbed:
                    try ScrubLoop(url: url, echoFeedback: layer.echoFeedback, echoLevel: layer.echoLevel)
                }
            }.value
            let player = try entity.prepareAudio(configuration: .init(), loop.renderHandler())
            pendingStops.removeValue(forKey: layer.id)?.cancel()
            layers[layer.id]?.player.stop()
            layers[layer.id] = (loop, player)
            return true
        } catch {
            return false
        }
    }

    func update(_ layer: SoundLayer) {
        guard let (loop, player) = layers[layer.id] else { return }
        (loop as? FilteredPadLoop)?.setCutoff(layer.cutoff)
        loop.setAudible(layer.isOn)
        player.gain = layer.gainDecibels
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

    /// Direction the haunting ball is moving: 1 up, -1 down, 0 still.
    func setScrubDirection(_ direction: Int, layerID: Int) {
        (layers[layerID]?.loop as? ScrubLoop)?.setDirection(direction)
    }
}
