import Foundation
import RealityKit

@MainActor
final class SpatialAudioService {
    private var filteredPad: (loop: FilteredPadLoop, player: AudioGeneratorController)?
    private var players: [Int: AudioPlaybackController] = [:]

    func prepare(layer: SoundLayer, on entity: Entity) async -> Bool {
        guard let url = Bundle.main.url(forResource: layer.filename, withExtension: "wav") else {
            return false
        }
        do {
            if layer.id == 0 {
                let loop = try await Task.detached { try FilteredPadLoop(url: url) }.value
                let player = try entity.prepareAudio(configuration: .init(), loop.renderHandler())
                filteredPad = (loop, player)
                return true
            }
            let resource = try await AudioFileResource(
                contentsOf: url,
                withName: layer.filename,
                configuration: .init(shouldLoop: true)
            )
            players[layer.id] = entity.prepareAudio(resource)
            return true
        } catch {
            return false
        }
    }

    func update(_ layer: SoundLayer) {
        let gain = layer.volume > 0 ? 20 * log10(layer.volume) : -.infinity
        if layer.id == 0, let pad = filteredPad {
            pad.loop.setCutoff(layer.cutoff)
            pad.player.gain = gain
            if layer.isOn && !pad.player.isPlaying { pad.player.play() }
            if !layer.isOn && pad.player.isPlaying { pad.player.stop() }
            return
        }
        guard let player = players[layer.id] else { return }
        player.gain = gain
        if layer.isOn && !player.isPlaying { player.play() }
        if !layer.isOn && player.isPlaying { player.pause() }
    }
}
