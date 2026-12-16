import AVFAudio
import simd

@globalActor
actor FocusAudioExecutor {
    static let shared = FocusAudioExecutor()
}

/// Owns only the audio graph while the room is closed. Both outputs use the same
/// loop instances so their playheads, filters and echoes survive the handoff.
@FocusAudioExecutor
final class FocusPlayer {
    nonisolated struct Track: Sendable {
        let output: LayerAudioOutput
        let layer: SoundLayer
        let position: SIMD3<Float>
        let listenerPosition: SIMD3<Float>

        /// Approximate the room's natural rolloff for the stereo handoff. Inside one
        /// metre, keep the chosen level rather than amplifying close sources.
        var outputVolume: Float {
            Float(layer.volume) / max(1, simd_distance(position, listenerPosition))
        }
    }

    private let engine = AVAudioEngine()
    private var fadeIn: Task<Void, Never>?
    nonisolated let tracks: [Track]

    init(tracks: [Track]) throws {
        self.tracks = tracks
        guard let mono = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1) else {
            throw CocoaError(.coderInvalidValue)
        }
        for track in tracks {
            let node = Self.source(for: track.output, format: mono)
            engine.attach(node)
            try engine.connectNode(node, to: engine.mainMixerNode, format: mono)
            node.volume = track.outputVolume
            let offset = track.position - track.listenerPosition
            let distance = hypot(offset.x, offset.z)
            if distance > 0 { node.pan = offset.x / distance }
        }
    }

    private nonisolated static func source(for renderer: LayerAudioOutput, format: AVAudioFormat) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { @Sendable _, _, frames, output in
            renderer.render(output, frames: Int(frames))
        }
    }

    func play() throws {
        guard !tracks.isEmpty, !engine.isRunning else { return }
        engine.mainMixerNode.outputVolume = 0
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, options: .mixWithOthers)
        try session.setActive(true)
        try engine.start()
        // Start at silence even when the shared loops are already at full sustain.
        fadeIn = Task { [weak self] in
            for step in 1...40 {
                try? await Task.sleep(for: .milliseconds(15))
                guard !Task.isCancelled, let self else { return }
                engine.mainMixerNode.outputVolume = 0.5 * Float(step) / 40
            }
        }
    }

    func pause() {
        fadeIn?.cancel()
        fadeIn = nil
        engine.mainMixerNode.outputVolume = 0
        engine.pause()
    }
}
