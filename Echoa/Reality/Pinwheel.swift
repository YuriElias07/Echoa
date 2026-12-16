import RealityKit
import simd

@MainActor
final class Pinwheel {
    let root = Entity()
    let audioEmitter = Entity()
    let hitShape = ShapeResource.generateBox(size: [0.56, 0.58, 0.12])
    let rotor = Entity()
    private(set) var blades: [ModelEntity] = []
    private var leaves: [Entity] = []
    private(set) var angle: Float = 0
    private var tilt: Float = 0
    private var tiltVelocity: Float = 0

    init() {
        let stem = ModelEntity(
            mesh: .generateCylinder(height: 0.28, radius: 0.010),
            materials: [PhysicallyBasedMaterial.echoa(SoundObjectPalette.indigo, roughness: 0.4)]
        )
        stem.position = [0, -0.125, -0.034]
        let base = ModelEntity(
            mesh: .generateBox(size: [0.19, 0.06, 0.11], cornerRadius: 0.015),
            materials: [PhysicallyBasedMaterial.echoa(SoundObjectPalette.lilac, roughness: 0.48)]
        )
        base.position.y = -0.275
        let hub = ModelEntity(
            mesh: .generateSphere(radius: 0.044),
            materials: [PhysicallyBasedMaterial.echoa(SoundObjectPalette.plum, roughness: 0.38)]
        )
        root.addChild(stem)
        root.addChild(base)
        root.addChild(hub)
        root.addChild(audioEmitter)
        root.addChild(rotor)

        let colors = [SoundObjectPalette.petrol, SoundObjectPalette.apricot, SoundObjectPalette.honey]
        let widths: [Float] = [0.064, 0.047, 0.055]
        let lengths: [Float] = [0.115, 0.097, 0.107]
        let leafMesh = MeshResource.generateSphere(radius: 1)
        for index in colors.indices {
            let spoke = Entity()
            let direction = Float(index) * 2 * .pi / 3
            spoke.orientation = simd_quatf(angle: direction, axis: [0, 0, 1])
            let hinge = Entity()
            hinge.position.y = 0.030
            let leaf = ModelEntity(
                mesh: leafMesh, materials: [PhysicallyBasedMaterial.echoa(colors[index], roughness: 0.42)]
            )
            leaf.scale = [widths[index], lengths[index], 0.015]
            leaf.position = [0.025, lengths[index] * 0.87, 0]
            leaf.orientation = simd_quatf(angle: -0.28, axis: [0, 0, 1])
            hinge.addChild(leaf)
            spoke.addChild(hinge)
            rotor.addChild(spoke)
            leaves.append(hinge)
            blades.append(leaf)
        }
    }

    func turn(from previous: SIMD3<Float>, to current: SIMD3<Float>) -> Float {
        let start = SIMD2(previous.x, previous.y)
        let end = SIMD2(current.x, current.y)
        guard simd_length_squared(start) > 0.0025, simd_length_squared(end) > 0.0025 else { return 0 }
        let cross = start.x * end.y - start.y * end.x
        let delta = atan2(cross, simd_dot(start, end))
        guard delta.isFinite else { return 0 }
        rotate(by: delta)
        // Clockwise opens the filter. Half a turn spans the full range.
        return -delta / .pi
    }

    private func rotate(by delta: Float) {
        angle = (angle + delta).truncatingRemainder(dividingBy: 2 * .pi)
        rotor.orientation = simd_quatf(angle: angle, axis: [0, 0, 1])
        tiltVelocity = min(3, max(-3, tiltVelocity + delta * 12))
    }

    func animate(deltaTime: Float, phase: Float, isOn: Bool, reduceMotion: Bool) {
        if reduceMotion {
            tilt = 0
            tiltVelocity = 0
        } else {
            tiltVelocity += (-38 * tilt - 5.5 * tiltVelocity) * deltaTime
            tilt += tiltVelocity * deltaTime
        }
        for (index, leaf) in leaves.enumerated() {
            let breeze = isOn && !reduceMotion ? 0.10 * sin(phase * 1.55 + Float(index) * 2) : 0
            leaf.orientation = simd_quatf(angle: tilt + breeze, axis: [1, 0, 0])
        }
    }
}
