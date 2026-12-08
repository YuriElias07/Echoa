import RealityKit
import UIKit
import simd

@MainActor
final class PadReverse {
    let root = Entity()
    private let slider = Entity()
    private let travelLimit: Float = 0.17
    private let railAngle: Float = -0.24

    var volumeTravel: Float { 2 * travelLimit }
    var barDirection: SIMD3<Float> { simd_quatf(angle: railAngle, axis: [0, 0, 1]).act([0, 1, 0]) }

    init(volume: Double) {
        let boardMaterial = Self.material(UIColor(red: 0.14, green: 0.16, blue: 0.15, alpha: 1), roughness: 0.42)
        let yellowMaterial = Self.material(UIColor(red: 0.96, green: 0.78, blue: 0.04, alpha: 1), roughness: 0.3)
        let greenMaterial = Self.material(UIColor(red: 0.07, green: 0.56, blue: 0.36, alpha: 1), roughness: 0.34)
        let baseMaterial = Self.material(UIColor(red: 0.08, green: 0.09, blue: 0.10, alpha: 1), roughness: 0.5)

        let board = ModelEntity(
            mesh: .generateBox(size: [0.07, 0.50, 0.035], cornerRadius: 0.012),
            materials: [boardMaterial]
        )
        board.position = [0, 0.13, 0]
        board.orientation = simd_quatf(angle: railAngle, axis: [0, 0, 1])
        root.addChild(board)

        let base = ModelEntity(
            mesh: .generateBox(size: [0.19, 0.055, 0.13], cornerRadius: 0.025),
            materials: [baseMaterial]
        )
        base.position = [0, -0.15, 0]
        root.addChild(base)

        let post = ModelEntity(
            mesh: .generateCylinder(height: 0.27, radius: 0.012),
            materials: [greenMaterial]
        )
        post.position = [0.08, 0.26, 0]
        root.addChild(post)

        let sliderMesh = MeshResource.generateCylinder(height: 0.13, radius: 0.07)
        let disk = ModelEntity(mesh: sliderMesh, materials: [yellowMaterial])
        disk.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        slider.addChild(disk)
        slider.orientation = simd_quatf(angle: railAngle, axis: [0, 0, 1])
        slider.position.z = 0.04
        root.addChild(slider)
        setVolume(volume)
    }

    func setVolume(_ volume: Double) {
        let position = (Float(volume) - 0.5) * volumeTravel
        slider.position.y = position
    }

    private static func material(_ color: UIColor, roughness: Float) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: color)
        material.roughness = .init(floatLiteral: roughness)
        return material
    }
}
