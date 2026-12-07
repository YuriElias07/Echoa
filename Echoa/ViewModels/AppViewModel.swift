import RealityKit
import SwiftUI

@MainActor
@Observable
final class AppViewModel {
    let immersiveSpaceID = "ImmersiveSpace"
    enum ImmersiveSpaceState { case closed, inTransition, open }
    var immersiveSpaceState = ImmersiveSpaceState.closed

    var layers: [SoundLayer] = [
        SoundLayer(
            id: 0,
            name: "Pad contínuo",
            filename: "pad-continuo",
            initialPosition: [-1.00, 1.54, -1.55]
        ),
        SoundLayer(
            id: 1,
            name: "Shimmer",
            filename: "shimmer",
            initialPosition: [1.14, 1.72, -1.78],
            volume: 0.2
        ),
        SoundLayer(
            id: 2,
            name: "Arpejador",
            filename: "arpejador",
            initialPosition: [0.51, 1.25, -1.14]
        ),
        SoundLayer(
            id: 3,
            name: "Pad complementar",
            filename: "pad-complementar",
            initialPosition: [-0.52, 1.24, -1.18],
            volume: 0.1
        )
    ]
    func restorePositions() { resetCount += 1 }
    func toggleLayer(id: Int) {
        guard let index = layers.firstIndex(where: { $0.id == id }),
            layers[index].isAvailable
        else { return }
        layers[index].isOn.toggle()
    }

    var resetCount = 0
}
