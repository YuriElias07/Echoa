import RealityKit
import simd

@MainActor
final class SpatialScene {
    let audio = SpatialAudioService()
    var entities: [Int: ModelEntity] = [:]
    var visuals: [Int: Entity] = [:]
    var dragOrigins: [Int: SIMD3<Float>] = [:]
    private var lastReset = 0
    private(set) var balance: PadBalance?
    private var ribbonLength: Float = 0
    private var previousRibbonPosition: SIMD3<Float>?
    private var ribbonLean: Float = 0

    func makeLayer(_ layer: SoundLayer) -> ModelEntity {
        let entity = ModelEntity()
        let visual: Entity
        let hitShape: ShapeResource
        switch layer.id {
        case 0:
            let balance = PadBalance(volume: layer.volume)
            self.balance = balance
            visual = balance.root
            hitShape = .generateBox(size: [0.46, 0.29, 0.20])
        case 1:
            ribbonLength = ShimmerRibbon.lengthFraction(forVolume: layer.volume)
            visual = ShimmerRibbon.make(lengthFraction: ribbonLength)
            hitShape = ShimmerRibbon.hitShape(lengthFraction: ribbonLength)
        case 2:
            visual = GeometricToys.makeRings()
            GeometricToys.setRingVolume(layer.volume, on: visual)
            hitShape = .generateSphere(radius: 0.187)
        case 3:
            visual = GeometricToys.makeStack()
            GeometricToys.setStackVolume(layer.volume, on: visual)
            hitShape = .generateBox(size: [0.29, 0.46, 0.22]).offsetBy(translation: [0, 0.035, 0])
        default:
            visual = Entity()
            hitShape = .generateSphere(radius: 0.15)
        }
        entity.addChild(visual)
        visuals[layer.id] = visual
        entity.name = "layer-\(layer.id)"
        entity.position = layer.initialPosition
        entity.components.set(InputTargetComponent())
        entity.components.set(CollisionComponent(shapes: [hitShape]))
        entity.components.set(SpatialAudioComponent(directLevel: 0, reverbLevel: -12))
        entities[layer.id] = entity
        return entity
    }

    func update(layers: [SoundLayer], resetCount: Int) {
        for layer in layers {
            guard let entity = entities[layer.id], let visual = visuals[layer.id] else { continue }
            switch layer.id {
            case 0:
                balance?.setVolume(layer.volume)
            case 1:
                let length = ShimmerRibbon.lengthFraction(forVolume: layer.volume)
                if length != ribbonLength, let mesh = ShimmerRibbon.makeMesh(lengthFraction: length) {
                    (visual as? ModelEntity)?.model?.mesh = mesh
                    entity.components.set(CollisionComponent(shapes: [ShimmerRibbon.hitShape(lengthFraction: length)]))
                    ribbonLength = length
                }
            case 2:
                GeometricToys.setRingVolume(layer.volume, on: visual)
            case 3:
                GeometricToys.setStackVolume(layer.volume, on: visual)
            default:
                break
            }
            visual.components.set(OpacityComponent(opacity: layer.isOn ? 1 : 0.62))
            audio.update(layer)
            if lastReset != resetCount { entity.position = layer.initialPosition }
        }
        lastReset = resetCount
    }

    func animate(phase: Double, deltaTime: Float, reduceMotion: Bool) {
        balance?.animate(deltaTime: deltaTime, reduceMotion: reduceMotion)
        if let ribbon = visuals[1], let entity = entities[1] {
            let position = entity.position(relativeTo: nil)
            let displacement = position - (previousRibbonPosition ?? position)
            previousRibbonPosition = position
            let target = dragOrigins[1] == nil ? 0 : max(-0.28, min(0.28, -displacement.x / deltaTime * 0.18))
            ribbonLean += (target - ribbonLean) * min(1, deltaTime * 7)
            let angle = reduceMotion ? 0 : ribbonLean + Float(sin(phase * 1.4)) * 0.05
            ribbon.orientation = simd_quatf(angle: angle, axis: [0, 0, 1])
        }
        let rocking = dragOrigins[3] != nil ? 0.13 : 0.024
        let angle = reduceMotion ? 0 : Float(sin(phase * 3) * rocking)
        visuals[3]?.orientation = simd_quatf(angle: angle, axis: [0, 0, 1])
    }
}
