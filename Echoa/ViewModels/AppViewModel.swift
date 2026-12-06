import SwiftUI
import RealityKit

@MainActor
@Observable
final class AppViewModel {
    let immersiveSpaceID = "ImmersiveSpace"
    enum ImmersiveSpaceState { case closed, inTransition, open }
    var immersiveSpaceState = ImmersiveSpaceState.closed


    var layers: [SoundLayer] = [
        SoundLayer(id: 0, name: "Pad contínuo", filename: "pad-continuo", initialPosition: [-0.8, 1.3, -1.5]),
        SoundLayer(id: 1, name: "Shimmer", filename: "shimmer", initialPosition: [0.8, 1.5, -1.7], volume: 0.2),
        SoundLayer(id: 2, name: "Arpejador", filename: "arpejador", initialPosition: [0.4, 1.1, -1.1]),
        SoundLayer(id: 3, name: "Pad complementar", filename: "pad-complementar", initialPosition: [-1.2, 1.2, -0.8], volume: 0.1)
    ]
    func restorePositions() { resetCount += 1 }
    func toggleLayer(id: Int) {
        guard let index = layers.firstIndex(where: { $0.id == id }),
              layers[index].isAvailable else { return }
        layers[index].isOn.toggle()
    }

    var resetCount = 0
}
