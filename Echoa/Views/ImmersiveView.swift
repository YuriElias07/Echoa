import ARKit
import SwiftUI
import QuartzCore
import RealityKit
import simd

struct ImmersiveView: View {
    @Environment(AppViewModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scene = SpatialScene()

    private struct Pinch {
        let start: SIMD3<Float>
        var position: SIMD3<Float>
        let timestamp: TimeInterval
        let hand: Chirality?
    }

    private enum Interaction {
        case pending
        case volume(Double, axis: SIMD3<Float>, travel: Float)
        case orbitalVolume(Double, previousAngle: Float)
        case cutoff(Float)
        case move(origin: SIMD3<Float>, midpoint: SIMD3<Float>)
        case finished
    }

    @State private var pinches: [SpatialEventCollection.Event.ID: Pinch] = [:]
    @State private var targetID: Int?
    @State private var interaction = Interaction.pending
    private let movementThreshold: Float = 0.008

    var body: some View {
        RealityView { content in
            content.add(await CoastalRoom.make())
            for layer in model.layers {
                let entity = scene.makeLayer(layer)
                content.add(entity)
                let available = await scene.audio.prepare(layer: layer, on: entity)
                if let index = model.layers.firstIndex(where: { $0.id == layer.id }) {
                    model.layers[index].isAvailable = available
                }
            }
        } update: { _ in
            scene.update(layers: model.layers, resetCount: model.resetCount)
        }
        .gesture(SpatialEventGesture().targetedToAnyEntity()
            .onChanged { updatePinches($0) }
            .onEnded { value in
                updatePinches(value)
                resetInteraction()
            })
        .task(id: reduceMotion) {
            let start = CACurrentMediaTime()
            var previous = start
            while !Task.isCancelled {
                let now = CACurrentMediaTime()
                let delta = Float(min(0.033, max(0.001, now - previous)))
                previous = now
                scene.animate(phase: now - start, deltaTime: delta, reduceMotion: reduceMotion)
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    private func updatePinches(_ value: EntityTargetValue<SpatialEventCollection>) {
        for event in value.gestureValue {
            let hit = event.targetedEntity ?? value.entity
            let position = value.convert(event.location3D, from: .local, to: .scene)
            let point = SIMD3(Float(position.x), Float(position.y), Float(position.z))
            if event.phase == .active {
                recordPinch(event, hit: hit, point: point)
            } else {
                endPinch(event, point: point)
            }
        }

        guard let id = targetID, let entity = scene.entities[id], !pinches.isEmpty else {
            resetInteraction()
            return
        }
        if case .finished = interaction { return }
        if let left = pinches.values.first(where: { $0.hand == .left }),
           let right = pinches.values.first(where: { $0.hand == .right }) {
            moveLayer(id, entity: entity, midpoint: (left.position + right.position) * 0.5)
        } else if pinches.count == 1, let pinch = pinches.values.first {
            adjustLayer(id, pinch: pinch)
        }
    }

    private func recordPinch(_ event: SpatialEventCollection.Event, hit: Entity, point: SIMD3<Float>) {
        guard let id = layerID(hit), targetID == nil || targetID == id else { return }
        targetID = id
        if pinches[event.id] == nil {
            pinches[event.id] = Pinch(start: point, position: point,
                                      timestamp: event.timestamp, hand: event.chirality)
        } else {
            pinches[event.id]?.position = point
        }
    }

    private func endPinch(_ event: SpatialEventCollection.Event, point: SIMD3<Float>) {
        guard let pinch = pinches.removeValue(forKey: event.id), let targetID else { return }
        if case .pending = interaction, pinches.isEmpty, event.phase == .ended,
           event.timestamp - pinch.timestamp < 0.4,
           simd_distance(point, pinch.start) < movementThreshold {
            model.toggleLayer(id: targetID)
        }
        if case .move = interaction {
            scene.dragOrigins[targetID] = nil
            interaction = .finished
        }
    }

    private func moveLayer(_ id: Int, entity: Entity, midpoint: SIMD3<Float>) {
        if case .move(let origin, let startMidpoint) = interaction {
            entity.setPosition(origin + midpoint - startMidpoint, relativeTo: nil)
            return
        }

        // Joining the second hand turns this pinch into a move.
        switch interaction {
        case .volume(let initial, _, _), .orbitalVolume(let initial, _):
            model.layers[id].volume = initial
        case .cutoff(let initial):
            model.layers[id].cutoff = initial
        default:
            break
        }
        let origin = entity.position(relativeTo: nil)
        scene.dragOrigins[id] = origin
        interaction = .move(origin: origin, midpoint: midpoint)
    }

    private func adjustLayer(_ id: Int, pinch: Pinch) {
        let displacement = pinch.position - pinch.start
        if case .pending = interaction {
            interaction = adjustment(for: model.layers[id], pinch: pinch, displacement: displacement)
        }

        switch interaction {
        case .volume(let initial, let axis, let travel):
            model.layers[id].volume = initial + Double(simd_dot(displacement, axis) / travel)
        case .orbitalVolume(let initial, let previousAngle):
            guard let root = scene.visuals[id],
                  let angle = GeometricToys.ringAngle(at: pinch.position, relativeTo: root) else { return }
            model.layers[id].volume += GeometricToys.volumeChange(from: previousAngle, to: angle)
            interaction = .orbitalVolume(initial, previousAngle: angle)
        case .cutoff(let initial):
            model.layers[id].cutoff = initial + displacement.y / GeometricToys.travel
        default:
            break
        }
    }

    private func adjustment(for layer: SoundLayer, pinch: Pinch, displacement: SIMD3<Float>) -> Interaction {
        guard simd_length(displacement) >= movementThreshold else { return .pending }
        if layer.id == 2 {
            guard let root = scene.visuals[layer.id],
                  let angle = GeometricToys.ringAngle(at: pinch.start, relativeTo: root) else { return .pending }
            return .orbitalVolume(layer.volume, previousAngle: angle)
        }
        if layer.id == 0, let balance = scene.balance {
            let alongBar = simd_dot(displacement, balance.barDirection)
            if abs(alongBar) >= abs(displacement.y), abs(alongBar) >= movementThreshold {
                return .volume(layer.volume, axis: balance.barDirection, travel: balance.volumeTravel)
            }
            return abs(displacement.y) >= movementThreshold ? .cutoff(layer.cutoff) : .pending
        }
        guard abs(displacement.y) >= movementThreshold else { return .pending }
        return .volume(layer.volume, axis: [0, 1, 0], travel: GeometricToys.travel)
    }

    private func resetInteraction() {
        if let targetID { scene.dragOrigins[targetID] = nil }
        pinches.removeAll()
        targetID = nil
        interaction = .pending
    }

    private func layerID(_ entity: Entity) -> Int? {
        var current: Entity? = entity
        while let node = current {
            if node.name.hasPrefix("layer-") {
                return Int(node.name.dropFirst("layer-".count))
            }
            current = node.parent
        }
        return nil
    }
}
