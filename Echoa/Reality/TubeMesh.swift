import RealityKit
import simd

/// A round tube following a curve that lies in the XY plane.
enum TubeMesh {
    static func make(points: [SIMD3<Float>], radius: Float, sides: Int = 16) -> MeshResource? {
        guard points.count > 1 else { return nil }
        let depth = SIMD3<Float>(0, 0, 1)
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for (step, center) in points.enumerated() {
            let tangent = points[min(points.count - 1, step + 1)] - points[max(0, step - 1)]
            let across = simd_normalize(SIMD3<Float>(-tangent.y, tangent.x, 0))
            for side in 0..<sides {
                let angle = Float(side) / Float(sides) * 2 * .pi
                let normal = cos(angle) * across + sin(angle) * depth
                positions.append(center + radius * normal)
                normals.append(normal)

                if step < points.count - 1 {
                    let current = UInt32(step * sides + side)
                    let adjacent = UInt32(step * sides + (side + 1) % sides)
                    let stride = UInt32(sides)
                    indices += [current, adjacent, current + stride, adjacent, adjacent + stride, current + stride]
                }
            }
        }

        var descriptor = MeshDescriptor(name: "Tube")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
    }
}
