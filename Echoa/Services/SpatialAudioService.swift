import Foundation
import OSLog
import RealityKit

@MainActor
final class SpatialAudioService {
    private struct Source {
        let output: LayerAudioOutput
        let player: AudioGeneratorController
        var volume: Double?
        var cutoff: Float?
        var audible = false
        var playbackRequested = false
    }

    private let logger = Logger(subsystem: "Echoa", category: "SpatialAudio")
    private var layers: [Int: Source] = [:]
    private var pendingStops: [Int: Task<Void, Never>] = [:]

    private var suspended = false

    func prepare(layer: SoundLayer, on entity: Entity, reusing previous: LayerAudioOutput? = nil) async -> Bool {
        do {
            let output: LayerAudioOutput
            if let previous {
                output = previous
            } else {
                let loop = try await Self.load(layer)
                output = LayerAudioOutput(loop, outputScale: layer.outputScale)
            }
            try Task.checkCancellation()
            let player = try entity.prepareAudio(configuration: .init(), output.renderHandler())
            pendingStops.removeValue(forKey: layer.id)?.cancel()
            layers[layer.id]?.player.stop()
            layers[layer.id] = Source(output: output, player: player)
            return true
        } catch {
            logger.error("Falha ao preparar \(layer.name, privacy: .public): \(error.localizedDescription)")
            return false
        }
    }

    private static func load(_ layer: SoundLayer) async throws -> any AudibleLoop {
        let makeupGain = layer.boostFactor
        return try await Task.detached { () throws -> any AudibleLoop in
            switch layer.playback {
            case .filtered(let minimumCutoffHz):
                try FilteredPadLoop(
                    url: audioURL(for: layer), minimumCutoffHz: minimumCutoffHz,
                    crossfadeSeconds: layer.loopCrossfadeSeconds,
                    echoFeedback: layer.echoFeedback, echoLevel: layer.echoLevel, makeupGain: makeupGain
                )
            case .followsMovement:
                try MotionLoop(
                    url: audioURL(for: layer), echoFeedback: layer.echoFeedback,
                    echoLevel: layer.echoLevel, makeupGain: makeupGain
                )
            case .softString:
                MotionLoop.softString(makeupGain: makeupGain)
            }
        }.value
    }

    private nonisolated static func audioURL(for layer: SoundLayer) throws -> URL {
        guard let url = Bundle.main.url(forResource: layer.filename, withExtension: layer.fileExtension) else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: layer.filename])
        }
        return url
    }

    func focusTracks(
        for mix: [SoundLayer], positions: [Int: SIMD3<Float>], listenerPosition: SIMD3<Float>
    ) -> [FocusPlayer.Track] {
        mix.compactMap { layer in
            guard layer.isOn, let source = layers[layer.id] else { return nil }
            let position = positions[layer.id] ?? (listenerPosition + layer.initialPosition)
            return FocusPlayer.Track(output: source.output, layer: layer, position: position,
                                     listenerPosition: listenerPosition)
        }
    }

    func suspend() {
        guard !suspended else { return }
        suspended = true
        for task in pendingStops.values { task.cancel() }
        pendingStops.removeAll()
        for (id, source) in layers where source.playbackRequested {
            source.player.stop()
            layers[id]?.playbackRequested = false
            layers[id]?.audible = false
        }
    }

    func resume(with mix: [SoundLayer]) {
        suspended = false
        for layer in mix { update(layer) }
    }

    func update(_ layer: SoundLayer) {
        guard !suspended, let source = layers[layer.id] else { return }
        let player = source.player
        if source.cutoff != layer.cutoff, let filtered = source.output.loop as? FilteredPadLoop {
            filtered.setCutoff(layer.cutoff)
            layers[layer.id]?.cutoff = layer.cutoff
        }
        if source.volume != layer.volume {
            player.gain = layer.volumeDecibels
            layers[layer.id]?.volume = layer.volume
        }
        guard source.audible != layer.isOn else { return }
        layers[layer.id]?.audible = layer.isOn
        source.output.loop.setAudible(layer.isOn)
        logger.notice("Layer \(layer.id) switched on=\(layer.isOn)")
        if layer.isOn {
            pendingStops.removeValue(forKey: layer.id)?.cancel()
            if !source.playbackRequested {
                layers[layer.id]?.playbackRequested = true
                player.play()
            }
        } else if source.playbackRequested {
            let id = layer.id
            // Stopping the player cuts the echo, so wait for the fade and for the tail to die out.
            let tailMilliseconds = Int(EchoTail.tailSeconds(feedback: layer.echoFeedback) * 1_000)
            let stopDelay = FilteredPadLoop.fadeOutMilliseconds + 100 + tailMilliseconds
            pendingStops[id] = Task { [weak self, weak player] in
                try? await Task.sleep(for: .milliseconds(stopDelay))
                guard !Task.isCancelled else { return }
                player?.stop()
                self?.layers[id]?.playbackRequested = false
                self?.pendingStops[id] = nil
            }
        }
    }
}
