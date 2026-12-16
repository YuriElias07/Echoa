import Foundation

/// Preserves quiet samples and compresses loud ones smoothly toward the supplied peak.
nonisolated enum SoftLimiter {
    static let threshold: Float = 0.6

    static func process(_ input: Float, ceiling: Float = 1) -> Float {
        guard input.isFinite else { return 0 }
        let magnitude = abs(input)
        let knee = threshold * ceiling
        guard magnitude > knee else { return input }
        let room = ceiling - knee
        let limited = knee + room * tanhf((magnitude - knee) / room)
        return input < 0 ? -limited : limited
    }
}
