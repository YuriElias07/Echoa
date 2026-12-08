import ImageIO
import OSLog
import RealityKit
import UIKit

@MainActor
enum CoastalRoom {
    /// Slightly dims the baked room so the interactive objects stand out. 1 keeps the bake as rendered.
    private static let roomBrightness: CGFloat = 0.82

    static func make() async -> Entity {
        let environment = Entity()
        // Without a reverb in the scene, every source's reverb send would go nowhere.
        environment.components.set(ReverbComponent(reverb: .preset(.largeRoom)))
        let logger = Logger(subsystem: "Echoa", category: "SalaCromatica")
        var skyMaterial = UnlitMaterial(applyPostProcessToneMap: false)
        skyMaterial.color = .init(tint: UIColor(
            red: 0.77 * roomBrightness, green: 0.82 * roomBrightness, blue: 0.73 * roomBrightness, alpha: 1
        ))
        skyMaterial.faceCulling = .front
        let sky = ModelEntity(mesh: .generateSphere(radius: 90), materials: [skyMaterial])
        environment.addChild(sky)

        do {
            let room = try await Entity(named: "SalaCromatica.usdz", in: .main)
            // The immersive origin is the user's spot. A Blender y of -3.2 puts them just inside
            // the front arch (the portal sits at y = -2.28), close to the sofa and coffee tables.
            room.position = [-0.02, 0, -3.2]
            applyBakedLight(to: room)
            environment.addChild(room)
            let count = curtains(in: room).count
            logger.info("Sala Cromática carregada com \(count) cortinas animadas")
        } catch {
            logger.error("Falha ao preparar a Sala Cromática: \(error.localizedDescription)")
            environment.addChild(makeFallbackRoom())
        }
        do {
            if let url = Bundle.main.url(forResource: "CromaticaInterior", withExtension: "exr"),
               let source = CGImageSourceCreateWithURL(url as CFURL, nil),
               let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                let interior = try await EnvironmentResource(equirectangular: image)
                environment.components.set(ImageBasedLightComponent(source: .single(interior), intensityExponent: 1.0))
            }
        } catch {
            logger.error("Falha ao carregar a iluminação interna: \(error.localizedDescription)")
        }
        return environment
    }

    private static func makeFallbackRoom() -> Entity {
        let room = Entity()
        let plaster = material(UIColor(red: 0.68, green: 0.48, blue: 0.34, alpha: 1), roughness: 0.86)
        let floorMaterial = material(UIColor(red: 0.54, green: 0.35, blue: 0.23, alpha: 1), roughness: 0.72)
        let navy = material(UIColor(red: 0.015, green: 0.06, blue: 0.16, alpha: 1), roughness: 0.68)
        let ochre = material(UIColor(red: 0.92, green: 0.54, blue: 0.07, alpha: 1), roughness: 0.62)
        let green = material(UIColor(red: 0.08, green: 0.24, blue: 0.13, alpha: 1), roughness: 0.66)

        room.addChild(box(size: [5.8, 0.08, 4.8], position: [0, -0.04, -2.2], material: floorMaterial))
        room.addChild(box(size: [5.8, 3.2, 0.08], position: [0, 1.55, -4.6], material: plaster))
        room.addChild(box(size: [0.08, 3.2, 4.8], position: [-2.86, 1.55, -2.2], material: plaster))
        room.addChild(box(size: [0.08, 3.2, 4.8], position: [2.86, 1.55, -2.2], material: plaster))

        room.addChild(box(size: [1.65, 0.65, 0.68], position: [0, 0.48, -3.55], material: navy, radius: 0.14))
        room.addChild(box(size: [0.13, 0.66, 0.78], position: [-0.92, 0.50, -3.55], material: navy, radius: 0.07))
        room.addChild(box(size: [0.13, 0.66, 0.78], position: [0.92, 0.50, -3.55], material: navy, radius: 0.07))

        room.addChild(box(size: [0.95, 0.12, 0.62], position: [0, 0.09, -2.45], material: ochre, radius: 0.06))
        room.addChild(box(size: [0.12, 0.58, 0.12], position: [-0.36, -0.19, -2.45], material: ochre, radius: 0.04))
        room.addChild(box(size: [0.12, 0.58, 0.12], position: [0.36, -0.19, -2.45], material: green, radius: 0.04))

        room.addChild(box(size: [0.82, 0.62, 0.78], position: [1.25, 0.39, -2.75], material: ochre, radius: 0.15))
        room.addChild(box(size: [0.72, 0.10, 0.72], position: [-1.42, 0.05, -2.12], material: navy, radius: 0.14))
        room.addChild(box(size: [0.72, 1.25, 0.05], position: [1.82, 0.67, -4.42], material: green, radius: 0.25))

        let light = Entity()
        let warmLight = UIColor(red: 1, green: 0.62, blue: 0.35, alpha: 1)
        light.components.set(PointLightComponent(color: warmLight, intensity: 850, attenuationRadius: 5))
        light.position = [-0.8, 2.2, -1.8]
        room.addChild(light)
        return room
    }

    private static func box(
        size: SIMD3<Float>,
        position: SIMD3<Float>,
        material: PhysicallyBasedMaterial,
        radius: Float = 0
    ) -> ModelEntity {
        let mesh = MeshResource.generateBox(size: size, cornerRadius: radius)
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.position = position
        return entity
    }

    private static func material(_ color: UIColor, roughness: Float) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: color)
        material.roughness = .init(floatLiteral: roughness)
        return material
    }

    // The room export marks surfaces whose color textures already contain Cycles lighting.
    private static func applyBakedLight(to entity: Entity) {
        if var model = entity.components[ModelComponent.self] {
            model.materials = model.materials.map { material in
                guard let surface = material as? PhysicallyBasedMaterial,
                      surface.name?.contains("ChromaticBaked") == true,
                      let texture = surface.baseColor.texture else { return material }
                var baked = UnlitMaterial(applyPostProcessToneMap: false)
                baked.color = .init(tint: UIColor(white: roomBrightness, alpha: 1), texture: texture)
                baked.faceCulling = .none
                // Curtains are sheer linen: keep the window view readable through them.
                if entity.name.hasPrefix("ChromaticCurtain") {
                    baked.blending = .transparent(opacity: .init(floatLiteral: 0.55))
                }
                return baked
            }
            entity.components.set(model)
            if entity.name.hasPrefix("ChromaticCurtain"),
               !entity.components.has(BlendShapeWeightsComponent.self) {
                let mapping = BlendShapeWeightsMapping(meshResource: model.mesh)
                let weights = BlendShapeWeightsComponent(weightsMapping: mapping)
                if !weights.weightSet.isEmpty { entity.components.set(weights) }
            }
        }
        for child in entity.children {
            applyBakedLight(to: child)
        }
    }

    static func curtains(in entity: Entity) -> [Entity] {
        let own = entity.components.has(BlendShapeWeightsComponent.self) ? [entity] : []
        return own + entity.children.flatMap { curtains(in: $0) }
    }

    static func animateCurtain(_ entity: Entity, phase: Double) {
        guard var component = entity.components[BlendShapeWeightsComponent.self] else { return }
        let angle = phase * .pi / 4
        for index in component.weightSet.indices {
            var data = component.weightSet[index]
            for (weight, name) in data.weightNames.enumerated() {
                if name.hasSuffix("Brisa") { data.weights[weight] = Float(sin(angle)) }
                if name.hasSuffix("Retorno") { data.weights[weight] = Float(cos(angle)) }
            }
            component.weightSet[index] = data
        }
        entity.components.set(component)
    }
}
