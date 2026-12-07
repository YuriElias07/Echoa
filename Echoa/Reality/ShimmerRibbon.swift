import RealityKit
import UIKit
import simd

@MainActor
enum ShimmerRibbon {
    private static let height: Float = 0.42
    private static let width: Float = 0.066

    static func lengthFraction(forVolume volume: Double) -> Float {
        let level = Float((volume * 40).rounded() / 40)
        return 0.25 + 0.75 * level
    }

    static func hitShape(lengthFraction: Float) -> ShapeResource {
        let visibleHeight = height * lengthFraction
        let centerY = (visibleHeight - height) * 0.5
        return ShapeResource.generateBox(size: [0.29, visibleHeight + width + 0.05, 0.29])
            .offsetBy(translation: [0, centerY, 0])
    }

    static func make(lengthFraction: Float) -> ModelEntity {
        let ribbon = ModelEntity()
        if let mesh = makeMesh(lengthFraction: lengthFraction) {
            var satin = PhysicallyBasedMaterial()
            let lavender = UIColor(red: 0.68, green: 0.53, blue: 0.89, alpha: 1)
            satin.baseColor = .init(tint: lavender)
            satin.emissiveColor = .init(color: lavender)
            satin.emissiveIntensity = 0.35
            satin.metallic = 0.42
            satin.roughness = 0.38
            ribbon.model = ModelComponent(mesh: mesh, materials: [satin])
        }
        return ribbon
    }

    static func makeMesh(lengthFraction: Float) -> MeshResource? {
        let segments = 96
        let turns: Float = 1.65
        let height = Self.height
        let thickness: Float = 0.004
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for (radialSide, verticalSide) in [(1, -1), (1, 1), (-1, 1), (-1, -1)] {
            let side = SIMD2(Float(radialSide), Float(verticalSide))
            let nextSide = SIMD2(-side.y, side.x)
            let base = UInt32(positions.count)
            for step in 0...segments {
                let progress = lengthFraction * Float(step) / Float(segments)
                let angle = progress * turns * 2 * .pi + 0.35
                let radial = SIMD3<Float>(cos(angle), 0, sin(angle))
                let radius = 0.115 + 0.012 * sin(progress * .pi)
                let up = SIMD3<Float>(0, 1, 0)
                let center = radius * radial + (progress - 0.5) * height * up
                let faceNormal = simd_normalize(
                    (side.x + nextSide.x) * radial + (side.y + nextSide.y) * up
                )
                for corner in [side, nextSide] {
                    positions.append(center + corner.x * thickness * 0.5 * radial
                                     + corner.y * width * 0.5 * up)
                    normals.append(faceNormal)
                }
                if step < segments {
                    let index = base + UInt32(2 * step)
                    indices += [index, index + 1, index + 2, index + 1, index + 3, index + 2]
                }
            }
        }

        for step in [0, segments] {
            let base = UInt32(positions.count)
            let progress: Float = step == 0 ? 0 : lengthFraction
            let angle = progress * turns * 2 * .pi + 0.35
            let tangent = SIMD3<Float>(-sin(angle), 0, cos(angle))
            let direction: Float = step == 0 ? -1 : 1
            for face in 0..<4 {
                let corner = face * (segments + 1) * 2 + step * 2
                positions.append(positions[corner])
                normals.append(direction * tangent)
            }
            indices += step == 0
                ? [base, base + 2, base + 1, base, base + 3, base + 2]
                : [base, base + 1, base + 2, base, base + 2, base + 3]
        }

        var descriptor = MeshDescriptor(name: "Shimmer ribbon")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
    }
}
