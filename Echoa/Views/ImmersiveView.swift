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
        let depthOrigin: SIMD3<Float>
    }

    private enum Interaction {
        case pending
        case volume(Double, axis: SIMD3<Float>, travel: Float)
        case cutoff(Float)
        case wave
        case arc(from: Float)
        case depth(origin: SIMD3<Float>, axis: SIMD3<Float>, minimumOffset: Float)
        case move(origin: SIMD3<Float>, midpoint: SIMD3<Float>)
        case finished
    }

    @State private var pinches: [SpatialEventCollection.Event.ID: Pinch] = [:]
    @State private var targetID: Int?
    @State private var interaction = Interaction.pending
    @State private var guide: GuidePresentation?
    private let movementThreshold: Float = 0.008
    private let minimumDepth: Float = 0.65

    private struct GuidePresentation: Equatable {
        let layerID: Int
        let token = UUID()
    }

    var body: some View {
        RealityView { content, attachments in
            let room = await CoastalRoom.make()
            content.add(room)
            scene.curtains = CoastalRoom.curtains(in: room)
            for layer in model.layers {
                let entity = scene.makeLayer(layer)
                if room.components.has(ImageBasedLightComponent.self) {
                    entity.components.set(ImageBasedLightReceiverComponent(imageBasedLight: room))
                }
                content.add(entity)
                if let label = attachments.entity(for: layer.id) {
                    scene.placeGuide(label, for: layer.id, expanded: guide?.layerID == layer.id)
                }
                if layer.id == 1, let track = scene.waveTrack,
                   let index = model.indexOfLayer(id: layer.id) {
                    model.layers[index].cutoff = track.cutoff
                }
                let available = await scene.audio.prepare(layer: layer, on: entity)
                if let index = model.indexOfLayer(id: layer.id) {
                    model.layers[index].isAvailable = available
                }
            }
        } update: { _, attachments in
            scene.update(layers: model.layers, resetCount: model.resetCount)
            for layer in model.layers {
                if let label = attachments.entity(for: layer.id) {
                    scene.placeGuide(label, for: layer.id, expanded: guide?.layerID == layer.id)
                }
            }
        } attachments: {
            ForEach(model.layers) { layer in
                Attachment(id: layer.id) {
                    SoundObjectGuide(layer: layer, expanded: guide?.layerID == layer.id)
                }
            }
        }
        .gesture(SpatialEventGesture().targetedToAnyEntity()
            .onChanged { updatePinches($0) }
            .onEnded { value in
                updatePinches(value)
                resetInteraction()
            })
        .task(id: guide) {
            guard let shown = guide else { return }
            do {
                try await Task.sleep(for: .seconds(5))
                if guide == shown { guide = nil }
            } catch {
                // A new gesture replaced this hint.
            }
        }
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
                recordPinch(event, hit: hit, point: point, value: value)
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
            adjustLayer(id, entity: entity, pinch: pinch)
        }
    }

    private func recordPinch(
        _ event: SpatialEventCollection.Event,
        hit: Entity,
        point: SIMD3<Float>,
        value: EntityTargetValue<SpatialEventCollection>
    ) {
        guard let id = layerID(hit), targetID == nil || targetID == id else { return }
        targetID = id
        if pinches[event.id] == nil {
            if pinches.isEmpty { guide = GuidePresentation(layerID: id) }
            let depthOrigin = event.selectionRay.map { ray in
                let origin = value.convert(ray.origin, from: .local, to: .scene)
                return SIMD3(Float(origin.x), Float(origin.y), Float(origin.z))
            } ?? .zero
            pinches[event.id] = Pinch(start: point, position: point,
                                      timestamp: event.timestamp, hand: event.chirality, depthOrigin: depthOrigin)
        } else {
            pinches[event.id]?.position = point
        }
    }

    private func endPinch(_ event: SpatialEventCollection.Event, point: SIMD3<Float>) {
        guard let pinch = pinches.removeValue(forKey: event.id), let targetID else { return }
        if event.phase == .cancelled, pinches.isEmpty { guide = nil }
        if case .pending = interaction, pinches.isEmpty, event.phase == .ended,
           event.timestamp - pinch.timestamp < 0.4,
           simd_distance(point, pinch.start) < movementThreshold {
            model.toggleLayer(id: targetID)
        }
        if case .move = interaction {
            interaction = .finished
        }
    }

    private func moveLayer(_ id: Int, entity: Entity, midpoint: SIMD3<Float>) {
        guide = nil
        if case .move(let origin, let startMidpoint) = interaction {
            entity.setPosition(origin + midpoint - startMidpoint, relativeTo: nil)
            return
        }

        guard let index = model.indexOfLayer(id: id) else { return }
        // Joining the second hand turns this pinch into a move.
        switch interaction {
        case .volume(let initial, _, _):
            model.layers[index].volume = initial
        case .cutoff(let initial):
            model.layers[index].cutoff = initial
        default:
            break
        }
        let origin = entity.position(relativeTo: nil)
        interaction = .move(origin: origin, midpoint: midpoint)
    }

    private func adjustLayer(_ id: Int, entity: Entity, pinch: Pinch) {
        guard let index = model.indexOfLayer(id: id) else { return }
        let displacement = pinch.position - pinch.start
        if case .pending = interaction {
            let origin = entity.position(relativeTo: nil)
            interaction = depthAdjustment(from: pinch.depthOrigin, to: origin, displacement: displacement)
                ?? adjustment(for: model.layers[index], displacement: displacement)
        }

        switch interaction {
        case .volume(let initial, let axis, let travel):
            model.layers[index].volume = initial + Double(simd_dot(displacement, axis) / travel)
        case .cutoff(let initial):
            model.layers[index].cutoff = initial + displacement.y / 0.16
        case .wave:
            guard let track = scene.waveTrack else { return }
            let localPoint = track.root.convert(position: pinch.position, from: nil)
            let progress = track.progress(at: localPoint)
            track.setProgress(progress)
            model.layers[index].cutoff = track.cutoff
        case .arc(let initial):
            guard let arc = scene.haunting else { return }
            let start = arc.root.convert(position: pinch.start, from: nil)
            let current = arc.root.convert(position: pinch.position, from: nil)
            arc.setProgress(arc.progress(dragging: start, to: current, from: initial))
        case .depth(let origin, let axis, let minimumOffset):
            let offset = max(minimumOffset, simd_dot(displacement, axis))
            entity.setPosition(origin + axis * offset, relativeTo: nil)
        default:
            return
        }
        guide = nil
    }

    private func depthAdjustment(
        from viewer: SIMD3<Float>, to origin: SIMD3<Float>, displacement: SIMD3<Float>
    ) -> Interaction? {
        // Lock the horizontal push/pull axis when the gesture begins so turning does not bend the path.
        let offset = origin - viewer
        let horizontal = SIMD3(offset.x, 0, offset.z)
        let distance = simd_length(horizontal)
        guard distance > movementThreshold else { return nil }
        let axis = horizontal / distance
        let along = simd_dot(displacement, axis)
        let across = simd_length(displacement - along * axis)
        guard abs(along) >= movementThreshold, abs(along) > across * 1.25 else { return nil }
        return .depth(origin: origin, axis: axis, minimumOffset: min(0, minimumDepth - distance))
    }

    private func adjustment(for layer: SoundLayer, displacement: SIMD3<Float>) -> Interaction {
        guard simd_length(displacement) >= movementThreshold else { return .pending }
        if layer.id == 0, let balance = scene.balance {
            let alongBar = simd_dot(displacement, balance.barDirection)
            if abs(alongBar) >= abs(displacement.y), abs(alongBar) >= movementThreshold {
                return .volume(layer.volume, axis: balance.barDirection, travel: balance.volumeTravel)
            }
            return abs(displacement.y) >= movementThreshold ? .cutoff(layer.cutoff) : .pending
        }
        if layer.id == 1, scene.waveTrack != nil {
            return .wave
        }
        if layer.id == 2, let reverse = scene.reverse {
            return .volume(layer.volume, axis: reverse.barDirection, travel: reverse.volumeTravel)
        }
        if layer.id == 3, let arc = scene.haunting {
            return .arc(from: arc.progress)
        }
        guard abs(displacement.y) >= movementThreshold else { return .pending }
        return .volume(layer.volume, axis: [0, 1, 0], travel: 0.16)
    }

    private func resetInteraction() {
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
