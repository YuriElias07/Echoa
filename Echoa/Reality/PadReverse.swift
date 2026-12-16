import RealityKit
import UIKit
import simd

@MainActor
final class PadReverse {
    let root = Entity()
    let slider: ModelEntity
    private let travelLimit: Float = 0.17
    private let railTilt = simd_quatf(angle: -0.20, axis: [0, 0, 1])
    private let railCenter: SIMD3<Float> = [0.044, 0.09, 0]
    private let diskOffset: SIMD3<Float> = [-0.085, 0, 0.038]
    private let railSize: SIMD3<Float> = [0.146, 0.56, 0.018]

    var volumeTravel: Float { 2 * travelLimit }
    var barDirection: SIMD3<Float> { railTilt.act([0, 1, 0]) }
    var hintTravel: SIMD3<Float> {
        let travel = simd_dot(slider.position - railCenter - diskOffset, barDirection)
        return barDirection * (travel <= 0 ? 0.019 : -0.019)
    }

    var hitShape: ShapeResource {
        .generateBox(size: [0.46, 0.76, 0.33]).offsetBy(translation: [-0.038, 0.152, 0.036])
    }

    init(volume: Double) {
        let boardMaterial = PhysicallyBasedMaterial.echoa(SoundObjectPalette.lilac, roughness: 0.39)
        let stripeMaterial = PhysicallyBasedMaterial.echoa(SoundObjectPalette.plum, roughness: 0.48)
        let diskMaterial = PhysicallyBasedMaterial.echoa(SoundObjectPalette.aqua, roughness: 0.18)
        let postMaterial = PhysicallyBasedMaterial.echoa(SoundObjectPalette.honey, roughness: 0.22)
        let endMaterial = PhysicallyBasedMaterial.echoa(SoundObjectPalette.petrol, roughness: 0.22)

        let board = ModelEntity(mesh: .generateBox(size: railSize, cornerRadius: 0.001), materials: [boardMaterial])
        board.position = railCenter
        board.orientation = railTilt
        if let pattern = Self.stripeMesh(width: railSize.x, height: railSize.y, depth: railSize.z) {
            board.addChild(ModelEntity(mesh: pattern, materials: [stripeMaterial]))
        }
        root.addChild(board)

        let post = ModelEntity(mesh: .generateCylinder(height: 0.156, radius: 0.0115), materials: [postMaterial])
        let postSeat = railCenter + railTilt.act([-0.039, railSize.y / 2, 0])
        post.position = postSeat + [0, 0.076, 0]
        root.addChild(post)

        let endCap = ModelEntity(mesh: .generateCylinder(height: 0.232, radius: 0.034), materials: [endMaterial])
        endCap.orientation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1])
        endCap.position = [-0.063, -0.172, 0.059]
        root.addChild(endCap)

        // The support sits behind the board and shares the cylinder's baseline.
        if let foot = Self.supportMesh(radius: 0.058, width: 0.117) {
            let support = ModelEntity(mesh: foot, materials: [stripeMaterial])
            support.position = [-0.007, -0.206, -0.018]
            root.addChild(support)
        }

        let disk = MeshResource.generateCylinder(height: 0.022, radius: 0.135)
        slider = ModelEntity(mesh: disk, materials: [diskMaterial])
        root.addChild(slider)
        setVolume(volume)
    }

    func setVolume(_ volume: Double) {
        let travel = (Float(volume) - 0.5) * volumeTravel
        slider.position = railCenter + diskOffset + barDirection * travel
    }

    private static func stripeMesh(width: Float, height: Float, depth: Float) -> MeshResource? {
        let stripeCount = 10
        let toothSteps = 108
        let pitch = (width - 0.004) / Float(stripeCount)
        let patternedHeight = height - 0.003
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for face: Float in [1, -1] {
            let depthPosition = face * (depth / 2 + 0.0002)
            for stripe in 0..<stripeCount {
                let stripeLeft = -width / 2 + 0.003 + Float(stripe) * pitch
                let start = UInt32(positions.count)
                for step in 0...toothSteps {
                    let rowHeight = -patternedHeight / 2 + patternedHeight * Float(step) / Float(toothSteps)
                    let tooth = step.isMultiple(of: 2) ? 0 : pitch * 0.15
                    positions += [[stripeLeft + tooth, rowHeight, depthPosition],
                                  [stripeLeft + pitch * 0.55, rowHeight, depthPosition]]
                    normals += [[0, 0, face], [0, 0, face]]
                    guard step < toothSteps else { continue }
                    let vertex = start + UInt32(2 * step)
                    indices += face > 0 ? [vertex, vertex + 1, vertex + 2, vertex + 1, vertex + 3, vertex + 2]
                        : [vertex, vertex + 2, vertex + 1, vertex + 1, vertex + 2, vertex + 3]
                }
            }
        }

        var mesh = MeshDescriptor(name: "Serrated stripes")
        mesh.positions = MeshBuffers.Positions(positions)
        mesh.normals = MeshBuffers.Normals(normals)
        mesh.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [mesh])
    }

    private static func supportMesh(radius: Float, width: Float) -> MeshResource? {
        let steps = 20
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        for step in 0...steps {
            let angle = Float(step) * .pi / Float(steps)
            let normal = SIMD3<Float>(0, sin(angle), cos(angle))
            positions += [normal * radius + [-width / 2, 0, 0], normal * radius + [width / 2, 0, 0]]
            normals += [normal, normal]
            if step < steps {
                let vertex = UInt32(2 * step)
                indices += [vertex, vertex + 1, vertex + 2, vertex + 1, vertex + 3, vertex + 2]
            }
        }
        for end: Float in [-1, 1] {
            let center = UInt32(positions.count)
            let normal = SIMD3<Float>(end, 0, 0)
            positions.append(normal * (width / 2))
            normals.append(normal)
            for step in 0...steps {
                let arcPoint = positions[2 * step]
                positions.append([end * width / 2, arcPoint.y, arcPoint.z])
                normals.append(normal)
                guard step < steps else { continue }
                let vertex = center + UInt32(step) + 1
                indices += end < 0 ? [center, vertex, vertex + 1] : [center, vertex + 1, vertex]
            }
        }

        var mesh = MeshDescriptor(name: "Half-round support")
        mesh.positions = MeshBuffers.Positions(positions)
        mesh.normals = MeshBuffers.Normals(normals)
        mesh.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [mesh])
    }
}
