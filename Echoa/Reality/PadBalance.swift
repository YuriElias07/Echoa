import RealityKit
import UIKit
import simd

@MainActor
final class PadBalance {
    let root = Entity()
    private let pivot = Entity()
    let ball: ModelEntity
    private let ballRadius: Float = 0.044
    private let travelLimit: Float = 0.164
    private var tilt: Float = 0

    var volumeTravel: Float { 2 * travelLimit }
    var barDirection: SIMD3<Float> { pivot.orientation(relativeTo: nil).act([1, 0, 0]) }

    init(volume: Double) {
        let porcelain = Self.material(UIColor(red: 0.82, green: 0.91, blue: 0.92, alpha: 1))
        let coral = Self.material(UIColor(red: 0.95, green: 0.36, blue: 0.28, alpha: 1))
        let base = ModelEntity(
            mesh: .generateBox(size: [0.23, 0.026, 0.14], cornerRadius: 0.012),
            materials: [porcelain]
        )
        base.position.y = -0.151
        root.addChild(base)
        if let arcMesh = Self.makeCradle() {
            let cradle = ModelEntity(mesh: arcMesh, materials: [porcelain])
            cradle.position.y = -0.027
            root.addChild(cradle)
        }

        pivot.position.y = 0.01
        root.addChild(pivot)
        let beam = ModelEntity(
            mesh: .generateBox(size: [0.43, 0.014, 0.082], cornerRadius: 0.006),
            materials: [porcelain]
        )
        beam.components.set(InputTargetComponent())
        beam.components.set(CollisionComponent(shapes: [.generateBox(size: [0.43, 0.014, 0.082])]))
        pivot.addChild(beam)
        ball = ModelEntity(mesh: .generateSphere(radius: ballRadius), materials: [coral])
        pivot.addChild(ball)
        ball.components.set(InputTargetComponent())
        ball.components.set(CollisionComponent(shapes: [.generateSphere(radius: ballRadius)]))
        ball.position.y = ballRadius + 0.007
        setVolume(volume)
        root.orientation = simd_quatf(angle: -0.16, axis: [0, 1, 0])
    }

    func setVolume(_ volume: Double) {
        let position = (Float(volume) - 0.5) * volumeTravel
        ball.position.x = position
        ball.orientation = simd_quatf(angle: -position / ballRadius, axis: [0, 0, 1])
    }

    func animate(deltaTime: Float, reduceMotion: Bool) {
        let targetTilt = reduceMotion ? 0 : -0.12 * ball.position.x / travelLimit
        tilt += (targetTilt - tilt) * min(1, deltaTime * 8)
        pivot.orientation = simd_quatf(angle: tilt, axis: [0, 0, 1])
    }

    private static func material(_ color: UIColor) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: color)
        material.emissiveColor = .init(color: color)
        material.emissiveIntensity = 0.35
        material.roughness = 0.51
        return material
    }

    private static func makeCradle() -> MeshResource? {
        let arcSteps = 30
        let tubeSteps = 12
        let depth = SIMD3<Float>(0, 0, 1)
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for step in 0...arcSteps {
            let angle = Float.pi + Float(step) / Float(arcSteps) * .pi
            let radial = SIMD3<Float>(cos(angle), sin(angle), 0)
            for side in 0..<tubeSteps {
                let crossSection = Float(side) / Float(tubeSteps) * 2 * .pi
                let normal = cos(crossSection) * radial + sin(crossSection) * depth
                positions.append(0.094 * radial + 0.021 * normal)
                normals.append(normal)
                if step < arcSteps {
                    let current = UInt32(step * tubeSteps + side)
                    let adjacent = UInt32(step * tubeSteps + (side + 1) % tubeSteps)
                    let stride = UInt32(tubeSteps)
                    indices += [current, current + stride, adjacent, adjacent, current + stride, adjacent + stride]
                }
            }
        }

        var descriptor = MeshDescriptor(name: "Porcelain cradle")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
    }
}
