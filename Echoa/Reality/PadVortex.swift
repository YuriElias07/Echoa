import RealityKit
import UIKit
import simd

@MainActor
enum PadVortex {
    private static func spiralAngle(at progress: Float, arm: Int) -> Float {
        6 * progress + Float(arm) * .pi
    }

    private static func spiralRadius(at progress: Float) -> Float {
        0.021 + 0.201 * progress
    }

    static func make() async -> Entity {
        let vortex = Entity()
        let colors: [UIColor] = [
            UIColor(red: 1, green: 0.91, blue: 1, alpha: 1),
            UIColor(red: 1, green: 0.56, blue: 0.92, alpha: 1),
            UIColor(red: 0.76, green: 0.42, blue: 1, alpha: 1),
            UIColor(red: 0.47, green: 0.60, blue: 1, alpha: 1),
            UIColor(red: 0.42, green: 0.89, blue: 1, alpha: 1),
            UIColor(red: 0.50, green: 0.78, blue: 1, alpha: 1),
        ]
        var seed: UInt32 = 38
        func next() -> Float {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(seed >> 8) / 16_777_216
        }

        // One shared radial falloff softens the gas around both spiral arms.
        let glowTexture = await makeGlowTexture()
        var programDescriptor = UnlitMaterial.Program.Descriptor()
        programDescriptor.blendMode = .add
        programDescriptor.applyPostProcessToneMap = false
        let glowProgram = await UnlitMaterial.Program(
            descriptor: programDescriptor
        )

        for (band, color) in colors.enumerated() {
            let segment = Entity()
            segment.name = "spiralBand"
            vortex.addChild(segment)
            var positions: [SIMD3<Float>] = []
            var indices: [UInt32] = []
            let bandCount = Float(colors.count)
            let armCount = band == colors.count - 1 ? 1_200 : 1_800
            let particleCount = armCount + 280
            for particle in 0..<particleCount {
                // Overlap neighboring colors along the same spiral.
                let bandPosition = Float(band) + next() + (next() - 0.5) * 0.42
                let progress = min(1, max(0, bandPosition / bandCount))
                let angle = spiralAngle(at: progress, arm: particle % 2)
                let spread =
                    (next() + next() - 1) * (0.050 - 0.028 * progress)
                let radius = spiralRadius(at: progress) + spread
                var center = SIMD3<Float>(
                    radius * cos(angle),
                    radius * sin(angle),
                    (next() + next() - 1) * (0.035 - 0.019 * progress)
                )
                if particle >= armCount {
                    // Dust occupies the space above, below and beyond the disk.
                    let azimuth = next() * 2 * .pi
                    let dustRadius = 0.055 + 0.224 * sqrt(next())
                    center = [
                        dustRadius * cos(azimuth), dustRadius * sin(azimuth),
                        (next() + next() - 1) * 0.09,
                    ]
                }
                let size = 0.00045 + 0.0017 * pow(next(), 3)
                let base = UInt32(positions.count)
                // Each dot is a tiny octahedron, visible from every side.
                positions += [
                    center + [size, 0, 0], center + [0, size, 0],
                    center + [-size, 0, 0], center + [0, -size, 0],
                    center + [0, 0, size], center + [0, 0, -size],
                ]
                for edge in UInt32(0)..<4 {
                    let a = base + edge
                    let b = base + (edge + 1) % 4
                    indices += [a, b, base + 4, b, a, base + 5]
                }
            }
            var descriptor = MeshDescriptor(name: "Vortex band \(band)")
            descriptor.positions = MeshBuffers.Positions(positions)
            descriptor.primitives = .triangles(indices)
            if let mesh = try? MeshResource.generate(from: [descriptor]) {
                var stars = UnlitMaterial(applyPostProcessToneMap: false)
                stars.color = .init(tint: color)
                let starField = ModelEntity(mesh: mesh, materials: [stars])
                starField.name = "stars"
                segment.addChild(starField)
            }

            if let glowTexture {
                var gas = UnlitMaterial(program: glowProgram)
                gas.color = .init(tint: color, texture: .init(glowTexture))
                gas.blending = .transparent(opacity: .init(floatLiteral: 0.30))
                gas.faceCulling = .none
                gas.writesDepth = false
                if let clouds = glowMesh(band: band, bandCount: bandCount) {
                    let glow = ModelEntity(mesh: clouds, materials: [gas])
                    glow.name = "glow"
                    segment.addChild(glow)
                }
            }
        }

        for offset: SIMD3<Float> in [[0.105, 0.05, 0], [-0.105, -0.05, 0]] {
            let trail = Entity()
            trail.position = offset
            var emitter = ParticleEmitterComponent()
            emitter.emitterShape = .sphere
            emitter.emitterShapeSize = [0.10, 0.10, 0.05]
            emitter.particlesInheritTransform = false
            emitter.fieldSimulationSpace = .global
            emitter.isEmitting = false
            emitter.speed = 0.24
            emitter.speedVariation = 0.18
            emitter.mainEmitter.acceleration = [0, -0.55, 0]
            emitter.mainEmitter.birthRate = 0
            emitter.mainEmitter.lifeSpan = 1.1
            emitter.mainEmitter.lifeSpanVariation = 0.35
            emitter.mainEmitter.size = 0.004
            emitter.mainEmitter.sizeVariation = 0.0025
            emitter.mainEmitter.blendMode = .additive
            emitter.mainEmitter.color = .evolving(
                start: .random(a: colors[0], b: colors[4]),
                end: .single(colors[2].withAlphaComponent(0))
            )
            trail.components.set(emitter)
            vortex.addChild(trail)
        }
        return vortex
    }

    private static func makeGlowTexture() async -> TextureResource? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: 64, height: 64),
            format: format
        )
        let image = renderer.image { context in
            let stops = [1.0, 0.52, 0.12, 0.0].map {
                UIColor.white.withAlphaComponent($0).cgColor
            }
            guard
                let gradient = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: stops as CFArray,
                    locations: [0, 0.27, 0.62, 1]
                )
            else { return }
            let center = CGPoint(x: 32, y: 32)
            context.cgContext.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: 31.5,
                options: []
            )
        }
        guard let pixels = image.cgImage else { return nil }
        return try? await TextureResource(
            image: pixels,
            options: .init(semantic: .color)
        )
    }

    private static func glowMesh(band: Int, bandCount: Float) -> MeshResource? {
        var positions: [SIMD3<Float>] = []
        var uv: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        let samples = 32
        for arm in 0..<2 {
            for i in 0..<samples {
                let t = (Float(i) + 0.5) / Float(samples)
                let progress = (Float(band) + t) / bandCount
                let angle = spiralAngle(at: progress, arm: arm)
                let radius = spiralRadius(at: progress)
                let center = SIMD3<Float>(
                    radius * cos(angle),
                    radius * sin(angle),
                    0.008 * sin(3 * angle)
                )
                let width: Float = 0.049 - progress * 0.026
                let tangent =
                    SIMD3<Float>(-sin(angle), cos(angle), 0) * width * 1.35
                // Vary the inclination of the clouds so the glow has depth from the side.
                let tilt = 0.48 * sin(Float(i) * 2.4 + Float(arm))
                let across =
                    SIMD3<Float>(
                        cos(angle) * cos(tilt),
                        sin(angle) * cos(tilt),
                        sin(tilt)
                    ) * width
                let base = UInt32(positions.count)
                positions += [
                    center - tangent - across, center + tangent - across,
                    center + tangent + across, center - tangent + across,
                ]
                uv += [[0, 0], [1, 0], [1, 1], [0, 1]]
                indices += [base, base + 1, base + 2, base, base + 2, base + 3]
            }
        }
        var descriptor = MeshDescriptor(name: "Luminous gas \(band)")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uv)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
    }

    static func updateAppearance(on vortex: Entity, cutoff: Float, volume: Float, pulse: Float, isOn: Bool) {
        let brightness: Float = isOn ? 0.24 + 0.76 * cutoff : 0.18
        let visibleBands = 2 + 4 * volume
        for (index, band) in vortex.children.filter({ $0.name == "spiralBand" }).enumerated() {
            let fade = min(1, max(0, visibleBands - Float(index)))
            for child in band.children {
                if child.name == "stars" {
                    // Keep the edge locatable even at minimum volume.
                    let opacity = max(0.14, fade) * brightness
                    if child.components[OpacityComponent.self]?.opacity != opacity {
                        child.components.set(OpacityComponent(opacity: opacity))
                    }
                } else if let glow = child as? ModelEntity,
                          var material = glow.model?.materials.first as? UnlitMaterial {
                    child.isEnabled = isOn
                    guard isOn else { continue }
                    let opacity = (0.30 + 0.15 * pulse) * brightness * fade
                    material.blending = .transparent(opacity: .init(floatLiteral: opacity))
                    glow.model?.materials = [material]
                }
            }
        }
    }

    static func setTrail(
        on vortex: Entity,
        intensity: Float,
        volume: Float,
        isOn: Bool,
        reduceMotion: Bool
    ) {
        let activeRate = 35 + (intensity * 800 / 25).rounded() * 25
        let birthRate: Float = reduceMotion ? 0 : (isOn ? activeRate : 12)
        let lifespan = isOn ? 0.22 + 0.88 * Double((volume * 20).rounded()) / 20 : 0.45
        for trail in vortex.children {
            guard var emitter = trail.components[ParticleEmitterComponent.self],
                emitter.mainEmitter.birthRate != birthRate || emitter.mainEmitter.lifeSpan != lifespan
            else { continue }
            emitter.mainEmitter.birthRate = birthRate
            emitter.mainEmitter.lifeSpan = lifespan
            emitter.mainEmitter.lifeSpanVariation = lifespan * 0.3
            emitter.isEmitting = birthRate > 0
            let agitation = max(0, (birthRate - 35) / 800)
            emitter.speed = isOn ? 0.24 + agitation * 0.48 : 0.06
            emitter.speedVariation = isOn ? 0.18 + agitation * 0.25 : 0.025
            emitter.mainEmitter.size = isOn ? 0.004 : 0.0016
            emitter.mainEmitter.sizeVariation = isOn ? 0.0025 : 0.0006
            trail.components.set(emitter)
        }
    }
}
