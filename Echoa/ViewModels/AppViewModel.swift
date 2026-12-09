import SwiftUI

@MainActor
@Observable
final class AppViewModel {
    let immersiveSpaceID = "ImmersiveSpace"
    enum ImmersiveSpaceState { case closed, inTransition, open }
    var immersiveSpaceState = ImmersiveSpaceState.closed
    private let ambient = AmbientRoomPlayer()

    // Scene coordinates over the Sala Cromática furniture, including the room's placement offset.
    var layers: [SoundLayer] = [
        SoundLayer(
            id: 0,
            name: "Gangorra",
            filename: "pad-continuo",
            initialPosition: [-2.185, 1.47, -5.22], // Mesa lateral, above the lamp.
            reverbLevel: -12,
            echoFeedback: 0.5,
            gainBoost: 12.04
        ),
        SoundLayer(
            id: 1,
            name: "Onda",
            filename: "arpejador",
            initialPosition: [-0.12, 0.84, -3.13], // Mesa central.
            playback: .filtered(minimumCutoffHz: 2_200),
            reverbLevel: -12,
            echoFeedback: 0.6,
            volume: 0.35,
            gainBoost: 6.02
        ),
        SoundLayer(
            id: 2,
            name: "Disco",
            filename: "pad-reverse",
            initialPosition: [0.72, 0.65, -2.11], // Mesa baixa verde.
            reverbLevel: -12,
            echoFeedback: 0.5,
            volume: 0.5,
            gainBoost: -6.02
        ),
        SoundLayer(
            id: 3,
            name: "Arco",
            filename: "haunting-sounds",
            initialPosition: [-1.24, 1.02, -2.08], // Pufe azul.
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
