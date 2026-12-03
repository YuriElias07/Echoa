import SwiftUI
import RealityKit

@MainActor
@Observable
final class AppModel {
    let immersiveSpaceID = "ImmersiveSpace"
    enum ImmersiveSpaceState { case closed, inTransition, open }
    var immersiveSpaceState = ImmersiveSpaceState.closed

    struct Layer: Identifiable {
        let id: Int
        let name: String
        let filename: String
        let initialPosition: SIMD3<Float>
        var volume: Double = 0.6
        var isOn = false
        var isAvailable = false
    }

    var layers: [Layer] = [
        Layer(id: 0, name: "Pad contínuo", filename: "pad-continuo", initialPosition: [-0.8, 1.3, -1.5]),
        Layer(id: 1, name: "Shimmer", filename: "shimmer", initialPosition: [0.8, 1.5, -1.7]),
        Layer(id: 2, name: "Arpejador", filename: "arpejador", initialPosition: [0.4, 1.1, -1.1]),
        Layer(id: 3, name: "Pad complementar", filename: "pad-complementar", initialPosition: [-1.2, 1.2, -0.8])
    ]
    var selectedID: Int?
    var resetCount = 0
    var recallCount = 0
}
