import Foundation
import simd

struct SoundLayer: Identifiable {
    enum Playback: Equatable {
        /// A looping sound shaped by a low-pass filter whose cutoff never drops below `minimumCutoffHz`.
        case filtered(minimumCutoffHz: Float)
        /// A sound that plays only as far as something has moved, always forward, whichever way it goes.
        case followsMovement
    }

    let id: Int
    let name: String
    let filename: String
    let initialPosition: SIMD3<Float>
    var fileExtension = "wav"
    var playback = Playback.filtered(minimumCutoffHz: 180)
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
    /// Make-up gain in decibels for sounds recorded too quietly. It is applied inside the loop, before the
    /// limiter, so it makes the sound louder without letting its peaks clip.
    var gainBoost = 0.0

    /// The volume as the decibels the player should use.
    var volumeDecibels: Double {
        volume > 0 ? 20 * log10(volume) : -.infinity
    }

    /// The make-up gain as a plain multiplier.
    var boostFactor: Float {
        Float(pow(10, gainBoost / 20))
    }
}
