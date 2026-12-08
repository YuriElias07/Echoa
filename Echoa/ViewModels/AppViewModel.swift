import SwiftUI

@MainActor
@Observable
final class AppViewModel {
    let immersiveSpaceID = "ImmersiveSpace"
    enum ImmersiveSpaceState { case closed, inTransition, open }
    var immersiveSpaceState = ImmersiveSpaceState.closed
    private let ambient = AmbientRoomPlayer()

    var layers: [SoundLayer] = [
        SoundLayer(
            id: 0,
            name: "Pad contínuo",
            filename: "pad-continuo",
            initialPosition: [-1.20, 1.45, -1.35],
            reverbLevel: -12,
            echoFeedback: 0.5,
            gainBoost: 6.02
        ),
        SoundLayer(
            id: 1,
            name: "Arpejador",
            filename: "arpejador",
            initialPosition: [0.00, 1.80, -1.90],
            playback: .filtered(minimumCutoffHz: 2_200),
            reverbLevel: -12,
            echoFeedback: 0.6,
            volume: 0.35,
            gainBoost: 6.02
        ),
        SoundLayer(
            id: 2,
            name: "Pad reverse",
            filename: "pad-reverse",
            initialPosition: [1.15, 1.40, -1.35],
            reverbLevel: -12,
            echoFeedback: 0.5,
            volume: 0.5
        ),
        SoundLayer(
            id: 3,
            name: "Haunting",
            filename: "haunting-sounds",
            initialPosition: [0.00, 1.00, -1.25],
            playback: .followsMovement,
            reverbLevel: -6,
            echoFeedback: 0.75,
            echoLevel: 1.0,
            gainBoost: 12.04
        )
    ]
    func startAmbientSound() { ambient.start() }
    var isAmbientPlaying: Bool { ambient.isPlaying }
    func restorePositions() { resetCount += 1 }

    func indexOfLayer(id: Int) -> Int? {
        layers.firstIndex { $0.id == id }
    }

    func toggleLayer(id: Int) {
        guard let index = indexOfLayer(id: id),
            layers[index].isAvailable
        else { return }
        layers[index].isOn.toggle()
    }

    private(set) var resetCount = 0
}
