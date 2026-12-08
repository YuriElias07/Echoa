import RealityKit
import SwiftUI

@MainActor
@Observable
final class AppViewModel {
    let immersiveSpaceID = "ImmersiveSpace"
    enum ImmersiveSpaceState { case closed, inTransition, open }
    var immersiveSpaceState = ImmersiveSpaceState.closed
    let ambient = AmbientRoomPlayer()

    var layers: [SoundLayer] = [
        SoundLayer(
            id: 0,
            name: "Pad contínuo",
            filename: "pad-continuo",
            initialPosition: [-1.20, 1.45, -1.35]
        ),
        SoundLayer(
            id: 1,
            name: "Arpejador",
            filename: "arpejador",
            initialPosition: [0.00, 1.55, -1.80],
            volume: 0.35
        ),
        SoundLayer(
            id: 2,
            name: "Pad reverse",
            filename: "pad-reverse",
            initialPosition: [1.15, 1.40, -1.35],
            volume: 0.5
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
