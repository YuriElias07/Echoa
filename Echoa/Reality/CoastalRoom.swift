import ImageIO
import OSLog
import RealityKit
import UIKit

@MainActor
enum CoastalRoom {
    static func make() async -> Entity {
        let environment = Entity()
        let logger = Logger(subsystem: "Echoa", category: "CoastalRoom")
        var skyMaterial = UnlitMaterial()
        skyMaterial.color = .init(tint: UIColor(red: 0.61, green: 0.69, blue: 0.76, alpha: 1))
        do {
            let texture = try await TextureResource(named: "EnseadaSky.jpg", in: .main)
            skyMaterial.color = .init(texture: .init(texture))
        } catch {
            logger.error("Falha ao carregar o céu da enseada: \(error.localizedDescription)")
        }
        skyMaterial.faceCulling = .front
        let sky = ModelEntity(mesh: .generateSphere(radius: 90), materials: [skyMaterial])
        environment.addChild(sky)

        do {
            let room = try await Entity(named: "SalaDaEnseada.usdz", in: .main)
            // Align the Blender camera's floor point with the immersive space origin.
            room.position = [-0.46, 0, -6.95]
            applyBakedLight(to: room)
            environment.addChild(room)
            try await lightFurnishings(in: room)
        } catch {
            logger.error("Falha ao preparar a Sala da Enseada: \(error.localizedDescription)")
        }
        return environment
    }

    private static func lightFurnishings(in room: Entity) async throws {
        guard let url = Bundle.main.url(forResource: "EnseadaSky", withExtension: "jpg"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let sky = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return }
        let daylight = try await EnvironmentResource(equirectangular: sky)
        let light = Entity()
        light.components.set(ImageBasedLightComponent(source: .single(daylight), intensityExponent: 1))
        room.addChild(light)
        room.components.set(ImageBasedLightReceiverComponent(imageBasedLight: light))
    }

    // The room export marks surfaces whose color textures already contain Cycles lighting.
    private static func applyBakedLight(to entity: Entity) {
        if var model = entity.components[ModelComponent.self] {
            model.materials = model.materials.map { material in
                guard let surface = material as? PhysicallyBasedMaterial,
                      surface.name?.hasPrefix("CoastalBaked") == true,
                      let texture = surface.baseColor.texture else { return material }
                var baked = UnlitMaterial()
                baked.color = .init(texture: texture)
                baked.faceCulling = .none
                return baked
            }
            entity.components.set(model)
        }
        for child in entity.children {
            applyBakedLight(to: child)
        }
    }
}
