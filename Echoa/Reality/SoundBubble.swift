import RealityKit
import UIKit
import simd

/// A buoyant, spring-tethered body. While sealed, the instrument and its audio emitter travel with it.
@MainActor
final class SoundBubble {
    private struct Formation {
        var elapsed: Float = 0
        let scale: Float
        let opacity: Float
        let display: Transform
    }

    static let radius: Float = 0.205
    private static let bubbleGroup = CollisionGroup(rawValue: 1 << 9)
    private let root: ModelEntity
    private let display: Entity
    private let shell: ModelEntity
    private let instrumentCollision: CollisionComponent?
    private let bubbleCollision: CollisionComponent
    private let floatingBody: PhysicsBodyComponent
    private let previewTransform: Transform
    private var burstTime: Float?
    private var formation: Formation?
    var home: SIMD3<Float>
    var pull = SIMD3<Float>.zero

    init(root: ModelEntity, display: Entity) {
        self.root = root
        self.display = display
        home = root.position
        instrumentCollision = root.components[CollisionComponent.self]
        var film = PhysicallyBasedMaterial()
        film.baseColor = .init(tint: UIColor(red: 0.72, green: 0.89, blue: 1, alpha: 1))
        film.roughness = 0.16
        film.blending = .transparent(opacity: .init(floatLiteral: 0.19))
        shell = ModelEntity(mesh: .generateSphere(radius: Self.radius), materials: [film])
        shell.name = "bubble-film"

        let bounds = display.visualBounds(relativeTo: root)
        let scale = min(1, 1.68 * Self.radius / max(0.001, simd_length(bounds.extents)))
        previewTransform = Transform(scale: SIMD3(repeating: scale), translation: -bounds.center * scale)

        let shape = ShapeResource.generateSphere(radius: Self.radius)
        let filter = CollisionFilter(group: Self.bubbleGroup, mask: Self.bubbleGroup)
        bubbleCollision = CollisionComponent(shapes: [shape], filter: filter)
        var body = PhysicsBodyComponent(shapes: [shape], mass: 0.1, mode: .dynamic)
        body.isAffectedByGravity = false
        body.isRotationLocked = (true, true, true)
        body.linearDamping = 2
        floatingBody = body
    }

    @discardableResult
    func seal(animated: Bool = false) -> Bool {
        guard shell.parent == nil || burstTime != nil else { return false }
        if animated {
            let wasVisible = shell.parent != nil
            let scale: Float = wasVisible ? shell.scale.x : 0.65
            let opacity: Float = wasVisible ? shell.components[OpacityComponent.self]?.opacity ?? 1 : 0
            formation = Formation(scale: scale, opacity: opacity, display: display.transform)
            shell.scale = .init(repeating: scale)
            shell.components.set(OpacityComponent(opacity: opacity))
        } else {
            finishFormation()
        }
        burstTime = nil
        home = root.position
        pull = .zero
        if shell.parent == nil { root.addChild(shell) }
        root.components.set(bubbleCollision)
        root.components.set(floatingBody)
        root.components.set(PhysicsMotionComponent())
        return true
    }

    func burst() -> Bool {
        guard shell.parent != nil, burstTime == nil else { return false }
        formation = nil
        burstTime = 0
        root.components.remove(PhysicsBodyComponent.self)
        root.components.remove(PhysicsMotionComponent.self)
        if let instrumentCollision { root.components.set(instrumentCollision) }
        return true
    }

    func advance(delta: Float, phase: Float, reduceMotion: Bool) {
        guard shell.parent != nil else { return }
        if let elapsed = burstTime {
            burstTime = elapsed + delta
            if reduceMotion || elapsed + delta >= 0.20 {
                display.transform = Transform()
                shell.removeFromParent()
                burstTime = nil
                return
            }
            let fraction = delta / (0.20 - elapsed)
            shell.scale += (SIMD3(repeating: 1.28) - shell.scale) * fraction
            let opacity = shell.components[OpacityComponent.self]?.opacity ?? 1
            shell.components.set(OpacityComponent(opacity: opacity * (1 - fraction)))
            display.scale += (SIMD3(repeating: 1) - display.scale) * fraction
            display.position *= 1 - fraction
            return
        }
        advanceFormation(delta: delta, reduceMotion: reduceMotion)
        let drift: SIMD3<Float> = reduceMotion ? .zero : [0.009 * sin(phase), 0.017 * cos(phase), 0]
        guard var motion = root.components[PhysicsMotionComponent.self] else { return }
        // RealityKit integrates the velocity and resolves bubble-to-bubble contacts.
        let displacement = home + pull + drift - root.position
        motion.linearVelocity += (30 * displacement - 5 * motion.linearVelocity) * delta
        root.components.set(motion)
    }

    private func advanceFormation(delta: Float, reduceMotion: Bool) {
        guard var formation else { return }
        formation.elapsed += delta
        let progress = formation.elapsed / 0.34
        if reduceMotion || progress >= 1 {
            finishFormation()
            return
        }
        self.formation = formation
        let eased = progress * progress * (3 - 2 * progress)
        shell.scale = .init(repeating: formation.scale + (1 - formation.scale) * eased)
        let opacity = formation.opacity + (1 - formation.opacity) * eased
        shell.components.set(OpacityComponent(opacity: opacity))
        let blend = SIMD3(repeating: eased)
        display.scale = simd_mix(formation.display.scale, previewTransform.scale, blend)
        display.position = simd_mix(formation.display.translation, previewTransform.translation, blend)
    }

    private func finishFormation() {
        formation = nil
        shell.scale = .one
        shell.components.remove(OpacityComponent.self)
        display.transform = previewTransform
    }
}
