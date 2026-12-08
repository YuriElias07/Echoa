import RealityKit
import UIKit

extension PhysicallyBasedMaterial {
    static func echoa(_ color: UIColor, roughness: Float) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: color)
        material.roughness = .init(floatLiteral: roughness)
        return material
    }
}
