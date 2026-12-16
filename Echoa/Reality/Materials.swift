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

enum SoundObjectPalette {
    static let indigo = UIColor(red: 0.30, green: 0.31, blue: 0.52, alpha: 1)
    static let honey = UIColor(red: 0.97, green: 0.76, blue: 0.43, alpha: 1)
    static let petrol = UIColor(red: 0.16, green: 0.40, blue: 0.44, alpha: 1)
    static let pistachio = UIColor(red: 0.85, green: 0.91, blue: 0.62, alpha: 1)
    static let plum = UIColor(red: 0.34, green: 0.20, blue: 0.35, alpha: 1)
    static let lilac = UIColor(red: 0.79, green: 0.69, blue: 0.85, alpha: 1)
    static let aqua = UIColor(red: 0.38, green: 0.85, blue: 0.79, alpha: 1)
    static let apricot = UIColor(red: 1.00, green: 0.66, blue: 0.49, alpha: 1)
}
