import OSLog
import RealityKit
import UIKit

/// One hover clock per instrument. Only the movable meshes use its vertex offset.
/// The hit shapes, gesture coordinates and spatial audio emitters stay at rest.
@MainActor
final class InteractionHint {
    private static let logger = Logger(subsystem: "Echoa", category: "InteractionHint")
    private let root: ModelEntity
    private let parts: [ModelEntity]
    private let hover = HoverEffectComponent(.shader(
        .init(fadeInDuration: 0.06, fadeOutDuration: 0.08), groupID: .init()
    ))
    private let displacement: () -> SIMD3<Float>
    private(set) var active = false
    private var enabled = false
    private var travel = SIMD3<Float>.zero

    static func load() async -> ShaderGraphMaterial? {
        guard let url = Bundle.main.url(forResource: "InteractionHint", withExtension: "usda") else {
            logger.error("InteractionHint.usda missing from the app bundle")
            return nil
        }
        do {
            return try await ShaderGraphMaterial(named: "/Root/InteractionHint", from: url)
        } catch {
            logger.error("Cannot load hover material: \(error.localizedDescription)")
            return nil
        }
    }

    init?(
        root: ModelEntity, parts: [ModelEntity], template: ShaderGraphMaterial?,
        rotor: Entity? = nil, displacement: @escaping () -> SIMD3<Float> = { .zero }
    ) {
        guard let template else { return nil }
        self.displacement = displacement
        self.root = root
        self.parts = parts
        var materials: [ShaderGraphMaterial] = []
        do {
            for part in parts {
                guard let surface = part.model?.materials.first as? PhysicallyBasedMaterial else { return nil }
                var material = template
                try material.setParameter(name: "tint", value: .color(surface.baseColor.tint.cgColor))
                try material.setParameter(name: "roughness", value: .float(surface.roughness.scale))
                if let rotor {
                    let pivot = part.convert(position: .zero, from: rotor)
                    try material.setParameter(name: "pivot", value: .simd3Float(pivot))
                    try material.setParameter(name: "scale", value: .simd3Float(part.scale))
                    try material.setParameter(name: "degrees", value: .float(6))
                }
                materials.append(material)
            }
        } catch {
            Self.logger.error("Cannot configure hover material: \(error.localizedDescription)")
            return nil
        }
        for (part, material) in zip(parts, materials) {
            part.model?.materials = [material]
        }
    }

    func update(isOn: Bool, allowMotion: Bool) {
        // Keep the same focus group across gestures, volume updates and motion settings.
        if active != isOn {
            active = isOn
            root.components.set(isOn ? hover : HoverEffectComponent())
            for part in parts {
                if isOn { part.components.set(hover) } else { part.components.remove(HoverEffectComponent.self) }
            }
        }
        let enabled = isOn && allowMotion
        let travel = enabled ? displacement() : .zero
        guard self.enabled != enabled || (enabled && self.travel != travel) else { return }
        do {
            for part in parts {
                guard var material = part.model?.materials.first as? ShaderGraphMaterial else { continue }
                try material.setParameter(name: "enabled", value: .float(enabled ? 1 : 0))
                try material.setParameter(name: "travel", value: .simd3Float(travel))
                part.model?.materials = [material]
            }
            self.enabled = enabled
            self.travel = travel
        } catch {
            Self.logger.error("Cannot update hover motion: \(error.localizedDescription)")
        }
    }
}
