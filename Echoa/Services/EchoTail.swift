import Foundation

/// A feedback delay that keeps a sound ringing after its source goes quiet.
/// It belongs to a render thread, so it is a plain value with no locking.
nonisolated struct EchoTail: Sendable {
    static let delaySeconds = 0.42
    private static let sampleRate = 48_000.0
    /// Each repeat is a bit darker than the last, like a sound fading into a large room.
    private static let damping: Float = 0.35
    static let maxTailSeconds = 15.0
    static let defaultLevel: Float = 0.7

    private var buffer: [Float]
    private var index = 0
    private var damped: Float = 0
    private let feedback: Float
    private let level: Float

    /// `feedback` is how much of each repeat feeds the next one: 0 is no echo, close to 1 rings for a long time.
    /// `level` is how loud the repeats are next to the sound itself.
    init(feedback: Float, level: Float = EchoTail.defaultLevel) {
        self.feedback = min(0.95, max(0, feedback))
        self.level = max(0, level)
        buffer = Array(repeating: 0, count: Int(Self.delaySeconds * Self.sampleRate))
    }

    mutating func process(_ input: Float) -> Float {
        guard feedback > 0 else { return input }
        let delayed = buffer[index]
        damped += Self.damping * (delayed - damped)
        // A bad number in a feedback loop would repeat forever, so anything odd is dropped and tiny values flushed.
        var stored = input + damped * feedback
        if !stored.isFinite || abs(stored) < 1e-18 { stored = 0 }
        buffer[index] = stored
        index = (index + 1) % buffer.count
        // Scaling the echo by (1 - feedback) keeps long tails from getting louder than the sound itself.
        return input + delayed * level * (1 - feedback)
    }

    /// How long the echo takes to fade by 60 dB, capped so a silent player is not kept alive forever.
    static func tailSeconds(feedback: Float) -> Double {
        guard feedback > 0 else { return 0 }
        let clamped = Double(min(0.95, feedback))
        return min(maxTailSeconds, delaySeconds * 3 / -log10(clamped))
    }
}
