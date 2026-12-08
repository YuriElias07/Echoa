import Foundation
import RealityKit

@MainActor
final class SpatialAudioService {
    private var layers: [Int: (loop: FilteredPadLoop, player: AudioGeneratorController)] = [:]
    private var pendingStops: [Int: Task<Void, Never>] = [:]

    func prepare(layer: SoundLayer, on entity: Entity) async -> Bool {
        guard let url = Bundle.main.url(forResource: layer.filename, withExtension: "wav") else {
            return false
        }
        do {
            let loop = try await Task.detached {
                if layer.id == 1 {
                    return try FilteredPadLoop(url: url, minimumCutoffHz: 2_200)
                }
                return try FilteredPadLoop(url: url)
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
        loop.setCutoff(layer.cutoff)
        loop.setAudible(layer.isOn)
        player.gain = layer.volume > 0 ? 20 * log10(layer.volume) : -.infinity
        if layer.isOn {
            pendingStops.removeValue(forKey: layer.id)?.cancel()
            if !player.isPlaying { player.play() }
        } else if player.isPlaying, pendingStops[layer.id] == nil {
            let id = layer.id
            pendingStops[id] = Task { [weak self, weak player] in
                try? await Task.sleep(for: .milliseconds(FilteredPadLoop.fadeOutMilliseconds + 100))
                guard !Task.isCancelled else { return }
                player?.stop()
                self?.pendingStops[id] = nil
            }
        }
    }
}
