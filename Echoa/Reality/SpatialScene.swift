import ARKit
import OSLog
import QuartzCore
import RealityKit
import simd

@MainActor
final class SpatialScene {
    private var hintTemplate: ShaderGraphMaterial?
    private var hints: [Int: InteractionHint] = [:]
    private var reduceMotion = false
    var heldLayer: Int? {
        didSet {
            guard oldValue != heldLayer else { return }
            if let oldValue { updateHint(oldValue) }
            if let heldLayer { updateHint(heldLayer) }
        }
    }

    func loadInteractionHints(reduceMotion: Bool) async {
        self.reduceMotion = reduceMotion
        if hintTemplate == nil { hintTemplate = await InteractionHint.load() }
    }

    private var bubbles: [Int: SoundBubble] = [:]
    private var bubbleClick: AudioFileResource?
    private var bubbleReverse: AudioFileResource?
    private var layout = Transform(translation: [0, 1.5, 0])

    let audio = SpatialAudioService()
    private let trackingSession = ARKitSession()
    private let worldTracking = WorldTrackingProvider()

    var listenerPosition: SIMD3<Float> {
        if worldTracking.state == .running,
           let anchor = worldTracking.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()), anchor.isTracked {
            let translation = anchor.originFromAnchorTransform.columns.3
            return [translation.x, translation.y, translation.z]
        }
        // The room's origin is on the floor. Estimate ear height when tracking is unavailable.
        return [0, 1.5, 0]
    }

    func startListenerTracking() async {
        guard WorldTrackingProvider.isSupported else { return }
        do {
            try await trackingSession.run([worldTracking])
        } catch {
            Logger(subsystem: "Echoa", category: "SpatialAudio")
                .debug("Listener tracking unavailable: \(error.localizedDescription)")
        }
    }

    func stopListenerTracking() { trackingSession.stop() }

    private(set) var entities: [Int: ModelEntity] = [:]
    private var visuals: [Int: Entity] = [:]
    var curtains: [Entity] = []
    private var lastReset = 0
    private var restTransforms: [Int: Transform] = [:]
    private(set) var balance: PadBalance?
    private(set) var reverse: PadReverse?
    private(set) var waveTrack: WaveTrack?
    private(set) var pinwheel: Pinwheel?
    private var pinwheelLayerID: Int?
    private var pinwheelIsOn = false

    func loadBubbleSounds() async {
        if bubbleClick == nil { bubbleClick = await loadBubbleSound("bubble_click.mp3") }
        if bubbleReverse == nil { bubbleReverse = await loadBubbleSound("bubble_reverse.mp3") }
    }

    private func loadBubbleSound(_ filename: String) async -> AudioFileResource? {
        do {
            return try await AudioFileResource(named: filename)
        } catch {
            Logger(subsystem: "Echoa", category: "SpatialAudio")
                .error("Falha ao carregar \(filename): \(error.localizedDescription)")
            return nil
        }
    }

    func beginLoading(resetCount: Int) {
        lastReset = resetCount
        audio.suspend()
    }

    func makeLayer(_ layer: SoundLayer) -> ModelEntity {
        let entity = ModelEntity()
        let (visual, hitShape) = makeInstrument(for: layer, on: entity)
        let display = Entity()
        display.addChild(visual)
        entity.addChild(display)
        visuals[layer.id] = visual
        restTransforms[layer.id] = visual.transform
        entity.name = "layer-\(layer.id)"
        entity.position = layout.translation + layout.rotation.act(layer.initialPosition)
        entity.orientation = layout.rotation
        entity.components.set(InputTargetComponent())
        entity.components.set(CollisionComponent(shapes: [hitShape]))
        entity.components.set(HoverEffectComponent())
        updateHint(layer.id, isOn: layer.isOn)
        audioEmitter(for: layer.id, in: entity).components.set(
            SpatialAudioComponent(directLevel: 0, reverbLevel: layer.reverbLevel)
        )
        let bubble = SoundBubble(root: entity, display: display)
        bubbles[layer.id] = bubble
        if !layer.isOn { bubble.seal() }
        entities[layer.id] = entity
        return entity
    }

    private func makeInstrument(
        for layer: SoundLayer, on entity: ModelEntity
    ) -> (Entity, ShapeResource) {
        let hint: InteractionHint?
        let visual: Entity
        let hitShape: ShapeResource
        if layer.id == 0 {
            let balance = PadBalance(volume: layer.volume)
            self.balance = balance
            visual = balance.root
            hint = InteractionHint(root: entity, parts: [balance.ball], template: hintTemplate) {
                balance.hintTravel
            }
            hitShape = .generateBox(size: [0.46, 0.29, 0.20])
        } else if layer.id == 1 {
            let track = WaveTrack()
            waveTrack = track
            track.setInteractionEnabled(layer.isOn)
            visual = track.root
            hint = InteractionHint(root: entity, parts: [track.ball], template: hintTemplate) {
                track.hintTravel
            }
            hitShape = .generateBox(size: [0.98, 0.42, 0.12])
        } else if layer.id == 3 {
            let pinwheel = Pinwheel()
            self.pinwheel = pinwheel
            pinwheelLayerID = layer.id
            pinwheelIsOn = layer.isOn
            visual = pinwheel.root
            hint = InteractionHint(root: entity, parts: pinwheel.blades, template: hintTemplate, rotor: pinwheel.rotor)
            hitShape = pinwheel.hitShape
        } else {
            let reverse = PadReverse(volume: layer.volume)
            self.reverse = reverse
            visual = reverse.root
            hint = InteractionHint(root: entity, parts: [reverse.slider], template: hintTemplate) {
                reverse.hintTravel
            }
            hitShape = reverse.hitShape
        }
        hints[layer.id] = hint
        return (visual, hitShape)
    }

    func audioEmitter(for id: Int, in entity: Entity) -> Entity {
        if id == pinwheelLayerID, let pinwheel { return pinwheel.audioEmitter }
        return entity
    }

    func captureLayout() {
        guard worldTracking.state == .running,
              let anchor = worldTracking.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()), anchor.isTracked
        else { return }
        let pose = anchor.originFromAnchorTransform
        let yaw = atan2(pose.columns.2.x, pose.columns.2.z)
        let position = pose.columns.3
        layout = Transform(rotation: simd_quatf(angle: yaw, axis: [0, 1, 0]),
                           translation: [position.x, position.y, position.z])
    }

    func place(_ entity: Entity, at position: SIMD3<Float>, id: Int) {
        entity.position = position
        bubbles[id]?.home = position
        bubbles[id]?.pull = .zero
    }

    func pullBubble(id: Int, displacement: SIMD3<Float>) {
        bubbles[id]?.pull = displacement * min(1, 0.36 / max(0.001, simd_length(displacement)))
    }

    func update(layers: [SoundLayer], resetCount: Int) {
        if lastReset != resetCount { captureLayout() }
        for layer in layers {
            guard let entity = entities[layer.id], let bubble = bubbles[layer.id] else { continue }
            if layer.id == 0 { balance?.setVolume(layer.volume) }
            if layer.id == 2 { reverse?.setVolume(layer.volume) }
            if layer.id == 1 {
                waveTrack?.activityTarget = layer.isOn ? Float(layer.volume) : 0
                waveTrack?.setInteractionEnabled(layer.isOn)
            }
            if layer.id == pinwheelLayerID { pinwheelIsOn = layer.isOn }
            updateHint(layer.id, isOn: layer.isOn)
            updateBubble(bubble, on: entity, for: layer)
            audio.update(layer)
            if lastReset != resetCount {
                place(entity, at: layout.translation + layout.rotation.act(layer.initialPosition), id: layer.id)
                entity.orientation = layout.rotation
            }
        }
        lastReset = resetCount
    }

    private func updateHint(_ id: Int, isOn: Bool? = nil) {
        guard let hint = hints[id] else { return }
        hint.update(isOn: isOn ?? hint.active, allowMotion: !reduceMotion && heldLayer != id)
    }

    private func updateBubble(_ bubble: SoundBubble, on entity: Entity, for layer: SoundLayer) {
        if !layer.isOn {
            if bubble.seal(animated: true) {
                playBubbleSound(bubbleReverse, on: entity, gain: -16)
            }
        } else if bubble.burst() {
            playBubbleSound(bubbleClick, on: entity, gain: -12)
        }
    }

    private func playBubbleSound(_ sound: AudioFileResource?, on entity: Entity, gain: Audio.Decibel) {
        guard let sound else { return }
        let player = entity.prepareAudio(sound)
        player.gain = gain
        player.play()
    }

    func animate(phase: Double, deltaTime: Float, reduceMotion: Bool) {
        if self.reduceMotion != reduceMotion {
            self.reduceMotion = reduceMotion
            for id in hints.keys { updateHint(id) }
        }
        for (id, bubble) in bubbles {
            bubble.advance(delta: deltaTime, phase: Float(phase) + Float(id) * 1.7, reduceMotion: reduceMotion)
        }
        balance?.animate(deltaTime: deltaTime, reduceMotion: reduceMotion)
        waveTrack?.animate(deltaTime: deltaTime, reduceMotion: reduceMotion)
        pinwheel?.animate(deltaTime: deltaTime, phase: Float(phase), isOn: pinwheelIsOn, reduceMotion: reduceMotion)
        sway(phase: phase, reduceMotion: reduceMotion)
        for curtain in curtains {
            CoastalRoom.animateCurtain(curtain, phase: reduceMotion ? 0 : phase)
        }
    }

    /// Objects drift like they hang in the air. Only the visual moves: the draggable parent keeps
    /// the hit shape and the audio source steady.
    private func sway(phase: Double, reduceMotion: Bool) {
        let time = Float(phase)
        for (id, rest) in restTransforms {
            guard let visual = visuals[id] else { continue }
            guard !reduceMotion else {
                visual.transform = rest
                continue
            }
            let offset = Float(id)
            let bob = 0.012 * sin(time * 1.1 + offset * 2.1)
            let roll = simd_quatf(angle: 0.04 * sin(time * 0.8 + offset * 1.7), axis: [0, 0, 1])
            let pitch = simd_quatf(angle: 0.03 * sin(time * 0.65 + offset * 2.9), axis: [1, 0, 0])
            visual.transform = Transform(
                scale: rest.scale,
                rotation: roll * pitch * rest.rotation,
                translation: rest.translation + [0, bob, 0]
            )
        }
    }
}
