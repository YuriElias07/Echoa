import Foundation

/// Keeps a sound from ever going past full scale, which is what turns loud mixes into hiss and pops.
/// Quiet sound passes through untouched; above the threshold it bends smoothly toward 1 and never reaches past it.
nonisolated enum SoftLimiter {
    static let threshold: Float = 0.6

    static func process(_ input: Float) -> Float {
        guard input.isFinite else { return 0 }
        let magnitude = abs(input)
        guard magnitude > threshold else { return input }
        let room = 1 - threshold
        let limited = threshold + room * tanhf((magnitude - threshold) / room)
        return input < 0 ? -limited : limited
    }
}
