import SwiftUI
import RealityKit

@MainActor
@Observable
private final class SpatialScene {
    var entities: [Int: ModelEntity] = [:]
    var players: [Int: AudioPlaybackController] = [:]
    var dragOrigins: [Int: SIMD3<Float>] = [:]
    var lastReset = 0
    var lastRecall = 0
}

struct ImmersiveView: View {
    @Environment(AppModel.self) private var model
    @State private var scene = SpatialScene()
    private let colors: [UIColor] = [.systemPurple, .systemTeal, .systemMint, .systemPink]

    var body: some View {
        RealityView { content, attachments in
            for layer in model.layers {
                let material = SimpleMaterial(color: colors[layer.id].withAlphaComponent(0.85), isMetallic: true)
                let entity = ModelEntity(mesh: .generateSphere(radius: 0.14), materials: [material])
                entity.name = "layer-\(layer.id)"
                entity.position = layer.initialPosition
                entity.components.set(InputTargetComponent())
                entity.generateCollisionShapes(recursive: false)
                entity.components.set(SpatialAudioComponent())
                content.add(entity)
                scene.entities[layer.id] = entity

                if let url = Bundle.main.url(forResource: layer.filename, withExtension: "wav") {
                    do {
                        let resource = try await AudioFileResource.load(contentsOf: url, withName: layer.filename, configuration: .init(shouldLoop: true))
                        let player = entity.prepareAudio(resource)
                        scene.players[layer.id] = player
                        model.layers[layer.id].isAvailable = true
                    } catch {
                        model.layers[layer.id].isAvailable = false
                    }
                }
            }
            if let panel = attachments.entity(for: "controls") { content.add(panel) }
        } update: { _, attachments in
            for layer in model.layers {
                guard let entity = scene.entities[layer.id] else { continue }
                if let player = scene.players[layer.id] {
                    player.gain = layer.volume > 0 ? 20 * log10(layer.volume) : -.infinity
                    if layer.isOn && !player.isPlaying { player.play() }
                    if !layer.isOn && player.isPlaying { player.pause() }
                }
                if scene.lastReset != model.resetCount { entity.position = layer.initialPosition }
            }
            scene.lastReset = model.resetCount
            if scene.lastRecall != model.recallCount, let id = model.selectedID,
               let entity = scene.entities[id] {
                entity.position = model.layers[id].initialPosition
            }
            scene.lastRecall = model.recallCount
            if let panel = attachments.entity(for: "controls") {
                if let id = model.selectedID, let entity = scene.entities[id] {
                    panel.isEnabled = true
                    panel.position = entity.position + [0, -0.3, 0]
                } else {
                    panel.isEnabled = false
                }
            }
        } attachments: {
            Attachment(id: "controls") {
                if let id = model.selectedID {
                    @Bindable var model = model
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(model.layers[id].name).font(.headline)
                            Spacer()
                            Toggle("Ligado", isOn: $model.layers[id].isOn).labelsHidden()
                                .disabled(!model.layers[id].isAvailable)
                        }
                        Slider(value: $model.layers[id].volume, in: 0...1) { Text("Volume") }
                        if !model.layers[id].isAvailable {
                            Text("Áudio ainda não disponível").font(.caption).foregroundStyle(.secondary)
                        }
                        Button("Trazer de volta") { model.recallCount += 1 }
                    }
                    .padding(20).frame(width: 320).glassBackgroundEffect()
                }
            }
        }
        .gesture(TapGesture().targetedToAnyEntity().onEnded { value in
            if let id = layerID(value.entity) { model.selectedID = id }
        })
        .simultaneousGesture(DragGesture().targetedToAnyEntity()
            .onChanged { value in
                guard let id = layerID(value.entity), let entity = scene.entities[id] else { return }
                model.selectedID = id
                if scene.dragOrigins[id] == nil { scene.dragOrigins[id] = entity.position }
                let translation = value.convert(value.gestureValue.translation3D, from: .local, to: .scene)
                entity.position = (scene.dragOrigins[id] ?? entity.position) + translation
            }
            .onEnded { value in
                if let id = layerID(value.entity) { scene.dragOrigins[id] = nil }
            })
    }

    private func layerID(_ entity: Entity) -> Int? {
        guard entity.name.hasPrefix("layer-") else { return nil }
        return Int(entity.name.dropFirst("layer-".count))
    }
}
