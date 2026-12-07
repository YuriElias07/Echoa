import simd

struct SoundLayer: Identifiable {
    let id: Int
    let name: String
    let filename: String
    let initialPosition: SIMD3<Float>
    var volume: Double = 0.6 {
        didSet { volume = min(1, max(0, volume)) }
    }
    var cutoff: Float = 1 {
        didSet { cutoff = min(1, max(0, cutoff)) }
    }
    var isOn = false
    var isAvailable = false
}
