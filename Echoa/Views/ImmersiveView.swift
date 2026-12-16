import ARKit
import SwiftUI
import QuartzCore
import RealityKit
import simd

private struct Pinch {
    let start: SIMD3<Float>
    var position: SIMD3<Float>
    var handPosition: SIMD3<Float>?
    let timestamp: TimeInterval
    let hand: Chirality?
}

struct ImmersiveView: View {
    @Environment(AppViewModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scene = SpatialScene()

    private enum Interaction {
        case pending
        case bubbleDrag
        case volume(Double, axis: SIMD3<Float>, travel: Float)
        case cutoff(Float, axis: SIMD3<Float>)
        case wave(initial: Float, previous: SIMD3<Float>)
        case pinwheel(initial: Float, previous: SIMD3<Float>)
        case move(TwoHandPose)
        case finished
    }

    @State private var pinches: [SpatialEventCollection.Event.ID: Pinch] = [:]
    @State private var targetID: Int?
    @State private var interaction = Interaction.pending
    private let movementThreshold: Float = 0.008
    private let bubbleDragThreshold: Float = 0.024

    var body: some View {
        RealityView { content in
            scene.beginLoading(resetCount: model.resetCount)
            await scene.loadInteractionHints(reduceMotion: reduceMotion)
            await scene.loadBubbleSounds()
            await scene.startListenerTracking()
            let room = await CoastalRoom.make()
            guard !Task.isCancelled else { return }
            content.add(room)
            scene.curtains = CoastalRoom.curtains(in: room)
            scene.captureLayout()
            for layer in model.layers {
                let entity = scene.makeLayer(layer)
                if let transform = model.savedTransforms[layer.id] {
                    scene.place(entity, at: transform.translation, id: layer.id)
                    entity.orientation = transform.rotation
                }
                if room.components.has(ImageBasedLightComponent.self) {
                    entity.components.set(ImageBasedLightReceiverComponent(imageBasedLight: room))
                }
                content.add(entity)
                if layer.id == 1, let track = scene.waveTrack,
                   let index = model.indexOfLayer(id: layer.id) {
                    if let progress = model.savedWaveProgress { track.setProgress(progress) }
                    model.layers[index].volume = track.volume
                }
                let previous = model.focusPlayer?.tracks.first { $0.layer.id == layer.id }
                let emitter = scene.audioEmitter(for: layer.id, in: entity)
                let available = await scene.audio.prepare(
                    layer: layer, on: emitter, reusing: layer.playback == .followsMovement ? nil : previous?.output
                )
                guard !Task.isCancelled else { return }
                if let index = model.indexOfLayer(id: layer.id) {
                    model.layers[index].isAvailable = available
                }
            }
            await model.roomDidLoad(scene)
        } update: { _ in
            scene.update(layers: model.layers, resetCount: model.resetCount)
        }
        .gesture(SpatialEventGesture().targetedToAnyEntity()
            .onChanged { updatePinches($0) }
            .onEnded { value in
                updatePinches(value)
                resetInteraction()
            })
        .onChange(of: model.resetCount) {
            if !pinches.isEmpty { interaction = .finished }
        }
        .onDisappear {
            resetInteraction()
            scene.audio.suspend()
            scene.stopListenerTracking()
        }
        .task(id: scenePhase == .active ? reduceMotion : nil) {
            guard scenePhase == .active else { return }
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
        guard model.roomReady else { return }
        for event in value.gestureValue {
            let hit = event.targetedEntity ?? value.entity
            let position = value.convert(event.location3D, from: .local, to: .scene)
            let point = SIMD3(Float(position.x), Float(position.y), Float(position.z))
            if event.phase == .active {
                let handPosition = event.inputDevicePose.map { device in
                    let hand = value.convert(device.pose3D.position, from: .local, to: .scene)
                    return SIMD3(Float(hand.x), Float(hand.y), Float(hand.z))
                }
                recordPinch(event, hit: hit, point: point, handPosition: handPosition)
            } else {
                endPinch(event, point: point)
            }
        }

        guard let id = targetID, let entity = scene.entities[id], !pinches.isEmpty else {
            resetInteraction()
            return
        }
        if case .finished = interaction { return }
        if let index = model.indexOfLayer(id: id), !model.layers[index].isOn {
            if let pinch = pinches.values.first {
                let drag = pinch.position - pinch.start
                if simd_length(drag) >= bubbleDragThreshold {
                    interaction = .bubbleDrag
                    scene.pullBubble(id: id, displacement: drag)
                }
            }
            return
        }
        if let left = pinches.values.first(where: { $0.hand == .left }),
           let right = pinches.values.first(where: { $0.hand == .right }) {
            let pose = TwoHandPose(left: left.position, right: right.position,
                                   leftHand: left.handPosition, rightHand: right.handPosition)
            moveLayer(id, entity: entity, pose: pose)
        } else if pinches.count == 1, let pinch = pinches.values.first {
            adjustLayer(id, pinch: pinch)
        }
    }

    private func recordPinch(
        _ event: SpatialEventCollection.Event,
        hit: Entity,
        point: SIMD3<Float>,
        handPosition: SIMD3<Float>?
    ) {
        if pinches[event.id] != nil {
            pinches[event.id]?.position = point
            pinches[event.id]?.handPosition = handPosition
            return
        }
        guard let id = layerID(hit), targetID == nil || targetID == id else { return }
        scene.heldLayer = id
        targetID = id
        pinches[event.id] = Pinch(start: point, position: point, handPosition: handPosition,
                                  timestamp: event.timestamp, hand: event.chirality)
    }

    private func endPinch(_ event: SpatialEventCollection.Event, point: SIMD3<Float>) {
        guard let pinch = pinches.removeValue(forKey: event.id), let targetID else { return }
        guard let index = model.indexOfLayer(id: targetID) else { return }
        let tapTolerance = model.layers[index].isOn ? movementThreshold : bubbleDragThreshold
        if case .pending = interaction, pinches.isEmpty, event.phase == .ended,
           event.timestamp - pinch.timestamp < 0.4,
           simd_distance(point, pinch.start) < tapTolerance {
            model.toggleLayer(id: targetID)
            interaction = .finished
        }
        if case .move = interaction {
            interaction = .finished
        }
    }

    private func moveLayer(_ id: Int, entity: Entity, pose: TwoHandPose) {
        if case .move(let previous) = interaction {
            entity.transform = pose.applyingChange(from: previous, to: entity.transform)
            interaction = .move(pose)
            return
        }

        guard let index = model.indexOfLayer(id: id) else { return }
        // Joining the second hand turns this pinch into a move.
        switch interaction {
        case .volume(let initial, _, _):
            model.layers[index].volume = initial
        case .cutoff(let initial, _), .pinwheel(let initial, _):
            model.layers[index].cutoff = initial
        case .wave(let initial, _):
            if let track = scene.waveTrack {
                track.setProgress(initial)
                model.layers[index].volume = track.volume
            }
        default:
            break
        }
        interaction = .move(pose)
    }

    private func adjustLayer(_ id: Int, pinch: Pinch) {
        guard let index = model.indexOfLayer(id: id) else { return }
        let displacement = pinch.position - pinch.start
        if case .pending = interaction {
            interaction = adjustment(for: model.layers[index], pinch: pinch, displacement: displacement)
        }

        switch interaction {
        case .volume(let initial, let axis, let travel):
            model.layers[index].volume = initial + Double(simd_dot(displacement, axis) / travel)
        case .cutoff(let initial, let axis):
            model.layers[index].cutoff = initial + simd_dot(displacement, axis) / 0.16
        case .wave(let initial, let previous):
            guard let track = scene.waveTrack else { return }
            track.drag(by: track.root.convert(direction: pinch.position - previous, from: nil))
            interaction = .wave(initial: initial, previous: pinch.position)
            model.layers[index].volume = track.volume
        case .pinwheel(let initial, let previous):
            guard let pinwheel = scene.pinwheel else { return }
            let start = pinwheel.root.convert(position: previous, from: nil)
            let current = pinwheel.root.convert(position: pinch.position, from: nil)
            let change = pinwheel.turn(from: start, to: current)
            if change != 0 { model.layers[index].cutoff += change }
            interaction = .pinwheel(initial: initial, previous: pinch.position)
        default:
            return
        }
    }

    private func adjustment(for layer: SoundLayer, pinch: Pinch, displacement: SIMD3<Float>) -> Interaction {
        guard simd_length(displacement) >= movementThreshold else { return .pending }
        if layer.id == 0, let balance = scene.balance {
            let alongBar = simd_dot(displacement, balance.barDirection)
            let localUp = balance.root.orientation(relativeTo: nil).act([0, 1, 0])
            let vertical = abs(simd_dot(displacement, localUp))
            if abs(alongBar) >= vertical, abs(alongBar) >= movementThreshold {
                return .volume(layer.volume, axis: balance.barDirection, travel: balance.volumeTravel)
            }
            return vertical >= movementThreshold ? .cutoff(layer.cutoff, axis: localUp) : .pending
        }
        if layer.id == 1, let track = scene.waveTrack {
            return .wave(initial: track.progress, previous: pinch.start)
        }
        if layer.id == 2, let reverse = scene.reverse {
            let axis = reverse.root.orientation(relativeTo: nil).act(reverse.barDirection)
            return .volume(layer.volume, axis: axis, travel: reverse.volumeTravel)
        }
        if layer.id == 3, scene.pinwheel != nil {
            return .pinwheel(initial: layer.cutoff, previous: pinch.start)
        }
        guard abs(displacement.y) >= movementThreshold else { return .pending }
        return .volume(layer.volume, axis: [0, 1, 0], travel: 0.16)
    }

    private func resetInteraction() {
        scene.heldLayer = nil
        if let targetID { scene.pullBubble(id: targetID, displacement: .zero) }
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
