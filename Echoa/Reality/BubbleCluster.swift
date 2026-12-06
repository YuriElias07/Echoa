import RealityKit
import UIKit
import simd

@MainActor
final class BubbleCluster {
    let root = Entity()
    private let bubbles: [ModelEntity]
    private let sparkles = Entity()
    private var motionPhase: Float = 0

    init(volume: Double, shellTexture: TextureResource?) {
        var shell = PhysicallyBasedMaterial()
        if let shellTexture {
            shell.baseColor = .init(texture: .init(shellTexture))
        } else {
            shell.baseColor = .init(tint: .systemTeal)
        }
        shell.blending = .transparent(opacity: .init(floatLiteral: 0.65))
        shell.roughness = 0.16
        shell.metallic = 0.35
        shell.clearcoat = 0.9
        shell.clearcoatRoughness = 0.12

        let mesh = MeshResource.generateSphere(radius: 1)
        bubbles = (0..<13).map { _ in ModelEntity(mesh: mesh, materials: [shell]) }
        for bubble in bubbles { root.addChild(bubble) }

        var emitter = ParticleEmitterComponent()
        emitter.emitterShape = .sphere
        emitter.emitterShapeSize = [0.32, 0.35, 0.24]
        emitter.speed = 0.08
        emitter.speedVariation = 0.05
        emitter.mainEmitter.birthRate = 0
        emitter.mainEmitter.lifeSpan = 1.25
        emitter.mainEmitter.size = 0.004
        emitter.mainEmitter.sizeVariation = 0.002
        emitter.mainEmitter.blendMode = .additive
        emitter.mainEmitter.color = .evolving(
            start: .single(UIColor(red: 1, green: 0.48, blue: 0.38, alpha: 0.85)),
            end: .single(UIColor(red: 1, green: 0.29, blue: 0.18, alpha: 0))
        )
        sparkles.components.set(emitter)
        root.addChild(sparkles)
        animate(volume: volume, deltaTime: 0, reduceMotion: true)
    }

    func animate(volume: Double, deltaTime: Float, reduceMotion: Bool) {
        let level = Float(volume)
        if !reduceMotion { motionPhase += deltaTime * (0.30 + 2.4 * level) }

        let visibleCount = 2 + 11 * level
        for (index, bubble) in bubbles.enumerated() {
            let visibility = min(1, max(0, visibleCount - Float(index)))
            bubble.isEnabled = visibility > 0
            guard bubble.isEnabled else { continue }

            // Reveal bubbles across the cluster, rather than filling from top to bottom.
            let seed = Float((index * 5 + 1) % bubbles.count)
            let angle = seed * 2.39996
            let elevation = 1 - 2 * (seed + 0.5) / Float(bubbles.count)
            let horizontal = sqrt(max(0, 1 - elevation * elevation))
            let rest = SIMD3<Float>(cos(angle) * horizontal * 0.19,
                                    elevation * 0.21,
                                    sin(angle) * horizontal * 0.14)
            let phase = motionPhase * (1 + 0.035 * seed) + angle
            let agitation: Float = reduceMotion ? 0 : 0.010 + 0.052 * level
            let drift = SIMD3<Float>(sin(phase), sin(phase * 1.23), cos(phase * 0.8))
            bubble.position = rest + drift * agitation

            let radius: Float = index < 3 ? 0.058 - Float(index) * 0.005 : 0.022 + 0.018 * abs(sin(angle))
            bubble.scale = SIMD3(repeating: radius * visibility)
            let rotation = reduceMotion ? angle : angle + phase * 0.55
            bubble.orientation = simd_quatf(angle: rotation, axis: simd_normalize([0.3, 1, 0.2]))
        }

        let rate = reduceMotion ? 0 : 4 + (level * 36).rounded()
        if var emitter = sparkles.components[ParticleEmitterComponent.self], emitter.mainEmitter.birthRate != rate {
            emitter.mainEmitter.birthRate = rate
            emitter.isEmitting = rate > 0
            emitter.speed = 0.06 + 0.16 * level
            sparkles.components.set(emitter)
        }
    }

    static func makeShellTexture() async -> TextureResource? {
        let width = 128
        let height = 64
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { context in
            for y in 0..<height {
                for x in 0..<width {
                    let u = 2 * Double.pi * Double(x) / Double(width)
                    let v = Double(y) / Double(height - 1)
                    let bands = 12 * v + 1.8 * sin(u + v * 3) + 0.6 * cos(3 * u)
                    let stripe = pow(0.5 + 0.5 * sin(bands), 4)
                    let hue = (0.58 + 0.22 * sin(bands + u) + 0.18 * cos(2 * u - v * 6))
                    let color = UIColor(hue: hue, saturation: 0.72, brightness: 0.64 + 0.34 * stripe,
                                        alpha: 0.22 + 0.72 * stripe)
                    context.cgContext.setFillColor(color.cgColor)
                    context.cgContext.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
        guard let pixels = image.cgImage else { return nil }
        return try? await TextureResource(image: pixels, options: .init(semantic: .color))
    }
}
