import ARKit
import SwiftUI
import QuartzCore
import RealityKit
import simd

struct ImmersiveView: View {
    @Environment(AppViewModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scene = SpatialScene()
    @State private var floatingPhase: Double = 0
    @State private var viewerPosition: SIMD3<Float>?

    private struct Pinch {
        let start: SIMD3<Float>
        var position: SIMD3<Float>
        let timestamp: TimeInterval
        let hand: Chirality?
        let startedOnBall: Bool
    }

    private enum Interaction {
        case pending
        case volume(Double, direction: SIMD3<Float>, travel: Float)
        case cutoff(Float, right: SIMD3<Float>)
        case move(origin: SIMD3<Float>, midpoint: SIMD3<Float>)
        case finished
    }

    @State private var pinches: [SpatialEventCollection.Event.ID: Pinch] = [:]
    @State private var targetID: Int?
    @State private var interaction = Interaction.pending
    private let movementThreshold: Float = 0.008

    var body: some View {
        RealityView { content in
            for layer in model.layers {
                let entity = await scene.makeLayer(layer)
                content.add(entity)
                let available = await scene.audio.prepare(layer: layer, on: entity)
                if let index = model.layers.firstIndex(where: { $0.id == layer.id }) {
                    model.layers[index].isAvailable = available
                }
            }
        } update: { _ in
            scene.update(layers: model.layers, resetCount: model.resetCount,
                         floatingPhase: floatingPhase, reduceMotion: reduceMotion)
        }
        .gesture(SpatialEventGesture().targetedToAnyEntity()
            .onChanged { updatePinches($0) }
            .onEnded { value in
                updatePinches(value)
                resetInteraction()
            })
        .task(id: reduceMotion) {
            let session = ARKitSession()
            let tracking = WorldTrackingProvider()
            if WorldTrackingProvider.isSupported {
                try? await session.run([tracking])
            }
            defer { session.stop() }

            var spin: Float = 0
            var energy: Float = 0
            var proximity: Float = 0
            var pulsePhase: Float = 0
            var previousPosition: SIMD3<Float>?
            var previousFrame = CACurrentMediaTime()
            let tilt = simd_quatf(angle: -.pi / 4, axis: [1, 0, 0])
            while !Task.isCancelled {
                let now = CACurrentMediaTime()
                let frameDuration = min(0.033, max(0.001, now - previousFrame))
                previousFrame = now
                floatingPhase += frameDuration
                scene.animateShimmer(phase: floatingPhase, deltaTime: Float(frameDuration),
                                     reduceMotion: reduceMotion)
                scene.arpeggiator?.animate(deltaTime: Float(frameDuration),
                                           reduceMotion: reduceMotion)
                if let cluster = scene.bubbleCluster {
                    cluster.animate(volume: model.layers[3].volume, deltaTime: Float(frameDuration),
                                    reduceMotion: reduceMotion)
                }
                if let visual = scene.visuals[0], let entity = scene.entities[0] {
                    let position = entity.position(relativeTo: nil)
                    let displacement = simd_length(position - (previousPosition ?? position))
                    previousPosition = position
                    if let viewer = scene.viewerPosition(using: tracking) {
                        let direction = viewer - position
                        let distance = simd_length(direction)
                        viewerPosition = viewer
                        let targetProximity = min(1, max(0, (1.9 - distance) / 1.1))
                        proximity += (targetProximity - proximity) * 0.12
                    }
                    let isDragging = scene.dragOrigins[0] != nil
                    let target = isDragging ? min(1, displacement * 110) : 0
                    energy += (target - energy) * (target > energy ? 0.35 : 0.09)
                    let layer = model.layers[0]
                    if !reduceMotion {
                        spin += layer.isOn ? 0.009 + proximity * 0.018 + energy * 0.046 : 0.003
                        pulsePhase += 0.016 * (1.2 + proximity * 6)
                    }
                    visual.orientation = tilt * simd_quatf(angle: spin, axis: [0, 0, 1])
                    visual.position.y = reduceMotion ? 0 : Float(sin(floatingPhase)) * 0.015
                    let scale = reduceMotion || !layer.isOn ? 1 : 1 + energy * 0.22
                    visual.scale = SIMD3(repeating: scale)
                    let agitation = min(1, proximity * 0.85 + energy * 0.25)
                    let volume = Float(layer.volume)
                    let trailIntensity = min(1, agitation * 0.65 + 0.35) * volume
                    PadVortex.setTrail(on: visual, intensity: trailIntensity, volume: volume, isOn: layer.isOn, reduceMotion: reduceMotion)
                    let pulse = reduceMotion ? 0 : sin(pulsePhase) * proximity
                    PadVortex.updateAppearance(on: visual, cutoff: layer.cutoff, volume: volume, pulse: pulse, isOn: layer.isOn)
                }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    private func updatePinches(_ value: EntityTargetValue<SpatialEventCollection>) {
        for event in value.gestureValue {
            let hit = (event.targetedEntity ?? value.entity)
            let position = value.convert(event.location3D, from: .local, to: .scene)
            let point = SIMD3(Float(position.x), Float(position.y), Float(position.z))

            if event.phase == .active {
                guard let id = layerID(hit), targetID == nil || targetID == id else { continue }
                targetID = id
                if pinches[event.id] == nil {
                    pinches[event.id] = Pinch(start: point, position: point,
                                              timestamp: event.timestamp, hand: event.chirality,
                                              startedOnBall: hit === scene.arpeggiator?.ball)
                } else {
                    pinches[event.id]?.position = point
                }
            } else if let pinch = pinches.removeValue(forKey: event.id) {
                if case .pending = interaction, pinches.isEmpty, event.phase == .ended,
                   event.timestamp - pinch.timestamp < 0.4,
                   simd_distance(point, pinch.start) < movementThreshold, let targetID {
                    model.toggleLayer(id: targetID)
                }
                if case .move = interaction, let targetID {
                    scene.dragOrigins[targetID] = nil
                    interaction = .finished
                }
            }
        }

        guard let id = targetID, let entity = scene.entities[id], !pinches.isEmpty else {
            resetInteraction()
            return
        }
        if case .finished = interaction { return }
        if let left = pinches.values.first(where: { $0.hand == .left }),
           let right = pinches.values.first(where: { $0.hand == .right }) {
            let midpoint = (left.position + right.position) * 0.5
            if case .move(let origin, let startMidpoint) = interaction {
                entity.setPosition(origin + midpoint - startMidpoint, relativeTo: nil)
            } else {
                // Joining the second hand turns this pinch into a move.
                if case .volume(let initial, _, _) = interaction { model.layers[id].volume = initial }
                if case .cutoff(let initial, _) = interaction { model.layers[id].cutoff = initial }
                let origin = entity.position(relativeTo: nil)
                scene.dragOrigins[id] = origin
                interaction = .move(origin: origin, midpoint: midpoint)
            }
            return
        }

        guard pinches.count == 1, let pinch = pinches.values.first,
              model.layers[id].isAvailable || id == 1 || id == 2 || id == 3 else { return }
        let displacement = pinch.position - pinch.start
        if case .pending = interaction {
            if id == 2, let balance = scene.arpeggiator {
                guard pinch.startedOnBall else { return }
                let direction = balance.barDirection
                guard abs(simd_dot(displacement, direction)) >= movementThreshold else { return }
                interaction = .volume(model.layers[id].volume, direction: direction, travel: balance.volumeTravel)
            } else {
                let right = viewerRight(relativeTo: entity.position(relativeTo: nil))
                let horizontal = simd_dot(displacement, right)
                guard max(abs(horizontal), abs(displacement.y)) >= movementThreshold else { return }
                if abs(displacement.y) >= abs(horizontal) {
                    interaction = .volume(model.layers[id].volume, direction: [0, 1, 0], travel: 0.16)
                } else if id == 0 {
                    interaction = .cutoff(model.layers[id].cutoff, right: right)
                }
            }
        }
        switch interaction {
        case .volume(let initial, let direction, let travel):
            let change = Double(simd_dot(displacement, direction) / travel)
            model.layers[id].volume = min(1, max(0, initial + change))
        case .cutoff(let initial, let right):
            model.layers[id].cutoff = min(1, max(0, initial + simd_dot(displacement, right) / 0.16))
        default:
            break
        }
    }

    private func resetInteraction() {
        if let targetID { scene.dragOrigins[targetID] = nil }
        pinches.removeAll()
        targetID = nil
        interaction = .pending
    }

    private func viewerRight(relativeTo center: SIMD3<Float>) -> SIMD3<Float> {
        let direction = (viewerPosition ?? [0, 1.4, 0]) - center
        let right = SIMD3(direction.z, 0, -direction.x)
        return simd_length(right) > 0.001 ? simd_normalize(right) : [1, 0, 0]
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
