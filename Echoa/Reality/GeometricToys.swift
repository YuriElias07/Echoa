import RealityKit
import UIKit
import simd

@MainActor
enum GeometricToys {
    static let travel: Float = 0.16
    private static let ringRadius: Float = 0.145

    static func makeRings() -> Entity {
        let root = Entity()
        if let mesh = ringMesh() {
            let mint = UIColor(red: 0.49, green: 0.80, blue: 0.69, alpha: 1)
            let yellow = UIColor(red: 0.99, green: 0.76, blue: 0.39, alpha: 1)
            let first = piece(mesh, color: mint)
            let second = piece(mesh, color: yellow)
            second.orientation = simd_quatf(angle: 0.95, axis: [0, 1, 0])
            root.addChild(first)
            root.addChild(second)
        }
        let ball = piece(.generateSphere(radius: 0.036), color: .systemPink)
        ball.name = "orbital-ball"
        root.addChild(ball)
        return root
    }

    static func setRingVolume(_ volume: Double, on root: Entity) {
        let angle = Float(volume) * 2 * .pi
        root.findEntity(named: "orbital-ball")?.position = [ringRadius * sin(angle), ringRadius * cos(angle), 0]
    }

    static func ringAngle(at point: SIMD3<Float>, relativeTo root: Entity) -> Float? {
        let local = root.convert(position: point, from: nil)
        guard hypot(local.x, local.y) > 0.025 else { return nil }
        return atan2(local.x, local.y)
    }

    static func volumeChange(from previousAngle: Float, to angle: Float) -> Double {
        let difference = angle - previousAngle
        return Double(atan2(sin(difference), cos(difference)) / (2 * .pi))
    }

    static func makeStack() -> Entity {
        let root = Entity()
        let lavender = UIColor(red: 0.64, green: 0.57, blue: 0.84, alpha: 1)
        let cream = UIColor(red: 0.97, green: 0.87, blue: 0.66, alpha: 1)
        let coral = UIColor(red: 0.94, green: 0.52, blue: 0.46, alpha: 1)
        let rocker = piece(.generateSphere(radius: 0.12), color: lavender)
        rocker.scale = [1.15, 0.43, 0.62]
        rocker.position.y = -0.135
        root.addChild(rocker)

        let block = piece(.generateBox(size: [0.15, 0.085, 0.12], cornerRadius: 0.018), color: cream)
        block.position.y = -0.055
        root.addChild(block)

        let top = piece(.generateBox(size: [0.085, 0.085, 0.085], cornerRadius: 0.019), color: coral)
        top.name = "lifting-piece"
        top.orientation = simd_quatf(angle: .pi / 5, axis: [0, 0, 1])
        root.addChild(top)
        return root
    }

    static func setStackVolume(_ volume: Double, on root: Entity) {
        root.findEntity(named: "lifting-piece")?.position.y = 0.042 + Float(volume) * travel
    }

    private static func piece(_ mesh: MeshResource, color: UIColor) -> ModelEntity {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: color)
        material.emissiveColor = .init(color: color)
        material.emissiveIntensity = 0.35
        material.roughness = 0.42
        return ModelEntity(mesh: mesh, materials: [material])
    }

    private static func ringMesh() -> MeshResource? {
        let steps = 56
        let sides = 12
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        for step in 0..<steps {
            let angle = Float(step) / Float(steps) * 2 * .pi
            let radial = SIMD3<Float>(cos(angle), sin(angle), 0)
            for side in 0..<sides {
                let tube = Float(side) / Float(sides) * 2 * .pi
                let normal = cos(tube) * radial + SIMD3<Float>(0, 0, sin(tube))
                positions.append(radial * ringRadius + normal * 0.013)
                normals.append(normal)
                let current = UInt32(step * sides + side)
                let around = UInt32(step * sides + (side + 1) % sides)
                let along = UInt32(((step + 1) % steps) * sides + side)
                let diagonal = UInt32(((step + 1) % steps) * sides + (side + 1) % sides)
                indices += [current, along, around, around, along, diagonal]
            }
        }
        var descriptor = MeshDescriptor(name: "Toy ring")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
    }
}
