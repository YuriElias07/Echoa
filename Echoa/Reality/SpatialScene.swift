import RealityKit
import simd

@MainActor
final class SpatialScene {
    static let guideEntityName = "object-guide"
    let audio = SpatialAudioService()
    private(set) var entities: [Int: ModelEntity] = [:]
    private var visuals: [Int: Entity] = [:]
    var curtains: [Entity] = []
    private var lastReset = 0
    private var restTransforms: [Int: Transform] = [:]
    private(set) var balance: PadBalance?
    private(set) var reverse: PadReverse?
    private(set) var waveTrack: WaveTrack?
    private(set) var haunting: HauntingArc?
    private var hauntingLayerID: Int?

    func makeLayer(_ layer: SoundLayer) -> ModelEntity {
        let entity = ModelEntity()
        let visual: Entity
        let hitShape: ShapeResource
        if layer.id == 0 {
            let balance = PadBalance(volume: layer.volume)
            self.balance = balance
            visual = balance.root
            hitShape = .generateBox(size: [0.46, 0.29, 0.20])
        } else if layer.id == 1 {
            let track = WaveTrack()
            waveTrack = track
            visual = track.root
            hitShape = .generateBox(size: [0.98, 0.42, 0.12])
        } else if layer.id == 3 {
            let arc = HauntingArc()
            haunting = arc
            hauntingLayerID = layer.id
            visual = arc.root
            hitShape = .generateBox(size: [0.34, 0.80, 0.20])
        } else {
            let reverse = PadReverse(volume: layer.volume)
            self.reverse = reverse
            visual = reverse.root
            hitShape = .generateBox(size: [0.30, 0.56, 0.22])
        }
        entity.addChild(visual)
        visuals[layer.id] = visual
        restTransforms[layer.id] = visual.transform
        entity.name = "layer-\(layer.id)"
        entity.position = layer.initialPosition
        entity.components.set(InputTargetComponent())
        entity.components.set(CollisionComponent(shapes: [hitShape]))
        entity.components.set(HoverEffectComponent())
        entity.components.set(SpatialAudioComponent(directLevel: 0, reverbLevel: layer.reverbLevel))
        entities[layer.id] = entity
        return entity
    }

    func placeGuide(_ guide: Entity, for id: Int, expanded: Bool) {
        guard let entity = entities[id] else { return }
        if guide.parent !== entity {
            guide.name = Self.guideEntityName
            guide.components.set(BillboardComponent())
            entity.addChild(guide)
        }
        let height: Float = switch id {
        case 0: 0.20
        case 1: 0.30
        case 2: 0.49
        default: 0.62
        }
        let scale: Float = switch id {
        case 0: 4
        case 1: 3.2
        default: 2.6
        }
        guide.scale = .init(repeating: scale)
        guide.position = [0, height + (expanded ? 0.22 : 0), 0]
    }

    func update(layers: [SoundLayer], resetCount: Int) {
        for layer in layers {
            guard let entity = entities[layer.id], let visual = visuals[layer.id] else { continue }
            if layer.id == 0 { balance?.setVolume(layer.volume) }
            if layer.id == 2 { reverse?.setVolume(layer.volume) }
            if layer.id == 1 { waveTrack?.activityTarget = layer.isOn ? 0.15 + 0.85 * layer.cutoff : 0 }
            let opacity: Float = layer.isOn ? 1 : 0.62
            if visual.components[OpacityComponent.self]?.opacity != opacity {
                visual.components.set(OpacityComponent(opacity: opacity))
            }
            audio.update(layer)
            if lastReset != resetCount { entity.position = layer.initialPosition }
        }
        lastReset = resetCount
    }

    func animate(phase: Double, deltaTime: Float, reduceMotion: Bool) {
        balance?.animate(deltaTime: deltaTime, reduceMotion: reduceMotion)
        waveTrack?.animate(deltaTime: deltaTime, reduceMotion: reduceMotion)
        if let hauntingLayerID {
            audio.setTravelled(haunting?.travelled ?? 0, layerID: hauntingLayerID)
        }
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
