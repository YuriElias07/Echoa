import simd

struct SoundLayer: Identifiable {
    let id: Int
    let name: String
    let filename: String
    let initialPosition: SIMD3<Float>
    var volume: Double = 0.6
    var cutoff: Float = 1
    var isOn = false
    var isAvailable = false
}
