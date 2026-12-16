import Foundation
import simd

struct SoundLayer: Identifiable {
    enum Playback: Equatable {
        /// A looping sound shaped by a low-pass filter whose cutoff never drops below `minimumCutoffHz`.
        case filtered(minimumCutoffHz: Float)
        /// A sound that plays only as far as something has moved, always forward, whichever way it goes.
        case followsMovement
        /// A soft bowed string synthesized in real time, advanced by the object's movement.
        case softString
    }

    let id: Int
    let name: String
    let filename: String
    /// Offset from the listener at room entry, in a level frame facing their viewing direction.
    let initialPosition: SIMD3<Float>
    var fileExtension = "wav"
    var playback = Playback.filtered(minimumCutoffHz: 180)
    var loopCrossfadeSeconds: Double = 0
    /// How much of the sound is sent to the scene reverb, in decibels.
    var reverbLevel = 0.0
    /// How much each echo feeds the next one after the sound goes quiet. 0 means no echo tail.
    var echoFeedback: Float = 0
    /// How loud the echoes are next to the sound itself. Only matters when `echoFeedback` is above 0.
    var echoLevel: Float = 0.7
    var volume: Double = 0.6 {
        didSet { volume = min(1, max(0, volume)) }
    }
    var cutoff: Float = 1 {
        didSet { cutoff = min(1, max(0, cutoff)) }
    }
    var isOn = false
    var isAvailable = false
    /// Per-sound gain adjustment in decibels, applied inside the loop before the limiter.
    var gainBoost = 0.0
    /// Fixed linear gain after the limiter, independent of the object's volume control.
    var outputScale: Float = 1

    /// The volume as the decibels the player should use.
    var volumeDecibels: Double {
        volume > 0 ? 20 * log10(volume) : -.infinity
    }

    /// The per-sound gain adjustment as a linear multiplier.
    var boostFactor: Float {
        Float(pow(10, gainBoost / 20))
    }
}
