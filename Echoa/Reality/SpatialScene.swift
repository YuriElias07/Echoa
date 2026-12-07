import ARKit
import QuartzCore
import RealityKit
import UIKit
import simd

@MainActor
final class SpatialScene {
    let audio = SpatialAudioService()
    var entities: [Int: ModelEntity] = [:]
    var visuals: [Int: Entity] = [:]
    var dragOrigins: [Int: SIMD3<Float>] = [:]
    private var lastReset = 0
    private(set) var arpeggiator: ArpeggiatorBalance?
    private(set) var bubbleCluster: BubbleCluster?
    private var shimmerLengthFraction: Float?
    private var previousShimmerPosition: SIMD3<Float>?
    private var shimmerLag: SIMD3<Float> = .zero
    private var shimmerLagVelocity: SIMD3<Float> = .zero
    private let colors: [UIColor] = [.systemPurple, .systemTeal, .systemMint, .systemPink]

    func viewerPosition(using tracking: WorldTrackingProvider) -> SIMD3<Float>? {
        guard tracking.state == .running,
              let device = tracking.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()),
              device.isTracked else { return nil }
        let translation = device.originFromAnchorTransform.columns.3
        return SIMD3(translation.x, translation.y, translation.z)
    }

    func makeLayer(_ layer: SoundLayer) async -> ModelEntity {
        let entity = ModelEntity()
        let visual: Entity
        let hitShape: ShapeResource
        switch layer.id {
        case 0:
            visual = await PadVortex.make()
            PadVortex.updateAppearance(on: visual, cutoff: layer.cutoff, volume: Float(layer.volume),
                                       pulse: 0, isOn: layer.isOn)
            hitShape = .generateSphere(radius: 0.24)
        case 1:
            let lengthFraction = ShimmerRibbon.lengthFraction(forVolume: layer.volume)
            visual = ShimmerRibbon.make(lengthFraction: lengthFraction)
            shimmerLengthFraction = lengthFraction
            hitShape = ShimmerRibbon.hitShape(lengthFraction: lengthFraction)
        case 2:
            let balance = ArpeggiatorBalance(volume: layer.volume)
            arpeggiator = balance
            visual = balance.root
            hitShape = ShapeResource.generateBox(size: [0.24, 0.15, 0.15])
                .offsetBy(translation: [0, -0.10, 0])
        case 3:
            let cluster = BubbleCluster(volume: layer.volume, shellTexture: await BubbleCluster.makeShellTexture())
            bubbleCluster = cluster
            visual = cluster.root
            hitShape = .generateBox(size: [0.58, 0.63, 0.50])
        default:
            let material = SimpleMaterial(color: colors[layer.id].withAlphaComponent(0.85), isMetallic: true)
            visual = ModelEntity(mesh: .generateSphere(radius: 0.14), materials: [material])
            hitShape = .generateSphere(radius: 0.17)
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

    func update(layers: [SoundLayer], resetCount: Int, floatingPhase: Double, reduceMotion: Bool) {
        for layer in layers {
            guard let entity = entities[layer.id] else { continue }
            if layer.id == 2 {
                let offset = Float(sin(floatingPhase + Double(layer.id))) * 0.025
                visuals[layer.id]?.position.y = reduceMotion ? 0 : offset
            }
            if layer.id == 1, let ribbon = visuals[layer.id] as? ModelEntity {
                let lengthFraction = ShimmerRibbon.lengthFraction(forVolume: layer.volume)
                if lengthFraction != shimmerLengthFraction,
                   let mesh = ShimmerRibbon.makeMesh(lengthFraction: lengthFraction) {
                    ribbon.model?.mesh = mesh
                    let hitShape = ShimmerRibbon.hitShape(lengthFraction: lengthFraction)
                    entity.components.set(CollisionComponent(shapes: [hitShape]))
                    shimmerLengthFraction = lengthFraction
                }
            }
            if layer.id == 2 { arpeggiator?.setVolume(layer.volume) }
            audio.update(layer)
            if lastReset != resetCount { entity.position = layer.initialPosition }
        }
        lastReset = resetCount
    }

    func animateShimmer(phase: Double, deltaTime: Float, reduceMotion: Bool) {
        guard let entity = entities[1], let ribbon = visuals[1] else { return }
        let position = entity.position(relativeTo: nil)
        let movement = position - (previousShimmerPosition ?? position)
        previousShimmerPosition = position

        if reduceMotion {
            shimmerLag = .zero
            shimmerLagVelocity = .zero
            ribbon.position = .zero
            ribbon.orientation = simd_quatf(angle: 0, axis: [0, 1, 0])
            return
        }

        var targetLag = SIMD3<Float>.zero
        if dragOrigins[1] != nil {
            let speed = simd_length(movement) / deltaTime
            if speed > 0.001 {
                targetLag = -simd_normalize(movement) * min(0.065, speed * 0.075)
            }
        }
        let acceleration = (targetLag - shimmerLag) * 125 - shimmerLagVelocity * 15
        shimmerLagVelocity += acceleration * deltaTime
        shimmerLag += shimmerLagVelocity * deltaTime

        let bob = Float(sin(phase + 1)) * 0.025
        ribbon.position = shimmerLag + [0, bob, 0]
        let yaw = simd_quatf(angle: Float(sin(phase * 0.65)) * 0.20, axis: [0, 1, 0])
        let pitch = simd_quatf(angle: shimmerLag.z * 4, axis: [1, 0, 0])
        let roll = simd_quatf(angle: -shimmerLag.x * 4, axis: [0, 0, 1])
        ribbon.orientation = roll * pitch * yaw
    }
}
