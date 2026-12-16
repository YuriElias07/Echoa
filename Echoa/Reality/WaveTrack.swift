import RealityKit
import UIKit
import simd

@MainActor
final class WaveTrack {
    private struct Vertex {
        var position: SIMD3<Float>
        var normal: SIMD3<Float>
    }

    let root = Entity()
    let ball: ModelEntity
    /// The ocean volume drives the rail motion. Zero lets the rail settle.
    var activityTarget: Float = 0

    private let amplitude: Float = 0.085
    private let width: Float = 0.82
    private let waveCount: Float = 2.5
    private let railRadius: Float = 0.014
    private let steps = 240
    private let sides = 16
    private let vibrationAmplitude: Float = 0.025
    private let ringDirections: [SIMD2<Float>]

    private var railMesh: LowLevelMesh?
    private(set) var progress: Float = 0.5
    private var activity: Float = 0
    private var wavePhase: Float = 0
    private var isSettled = false

    init() {
        let sideCount = sides
        ringDirections = (0..<sideCount).map { side in
            let angle = Float(side) / Float(sideCount) * 2 * .pi
            return SIMD2(cos(angle), sin(angle))
        }
        let trackMaterial = PhysicallyBasedMaterial.echoa(SoundObjectPalette.petrol, roughness: 0.34)
        let ballMaterial = PhysicallyBasedMaterial.echoa(SoundObjectPalette.honey, roughness: 0.27)
        ball = ModelEntity(mesh: .generateSphere(radius: 0.047), materials: [ballMaterial])
        ball.components.set(CollisionComponent(shapes: [.generateSphere(radius: 0.055)]))
        if let mesh = makeRail(), let resource = try? MeshResource(from: mesh) {
            railMesh = mesh
            let rail = ModelEntity(mesh: resource, materials: [trackMaterial])
            let endMesh = MeshResource.generateSphere(radius: railRadius)
            for end in [0, 1] as [Float] {
                let cap = ModelEntity(mesh: endMesh, materials: [trackMaterial])
                cap.position = point(at: end)
                rail.addChild(cap)
            }
            root.addChild(rail)
        }
        ball.name = "wave-ball"
        root.addChild(ball)
        setInteractionEnabled(false)
        setProgress(0.5)
    }

    func setInteractionEnabled(_ enabled: Bool) {
        var target = ball.components[InputTargetComponent.self] ?? InputTargetComponent()
        if target.isEnabled != enabled || !ball.components.has(InputTargetComponent.self) {
            target.isEnabled = enabled
            ball.components.set(target)
        }
    }

    /// A short chord along the resting rail. Limit travel even on the steepest slopes.
    var hintTravel: SIMD3<Float> {
        let next = progress + (progress <= 0.5 ? 0.026 : -0.026)
        let delta = SIMD3((next - progress) * width, baseHeight(at: next) - baseHeight(at: progress), 0)
        return delta * min(1, 0.024 / simd_length(delta))
    }

    /// Follow adjacent segments of the visible rail, so a nearby turn cannot steal the pinch.
    func drag(by delta: SIMD3<Float>) {
        guard delta.x.isFinite, delta.y.isFinite, delta.x != 0 || delta.y != 0 else { return }
        let start = point(at: progress)
        let target = start + SIMD3(delta.x, delta.y, 0)
        var best = progress
        var bestDistance = simd_distance_squared(target, start)
        for direction in [1, -1] {
            var from = progress
            var segment = direction > 0 ? Int(floor(from * Float(steps))) + 1 : Int(ceil(from * Float(steps))) - 1
            while (0...steps).contains(segment) {
                let endProgress = Float(segment) / Float(steps)
                let startPoint = point(at: from)
                let edge = point(at: endProgress) - startPoint
                let lengthSquared = simd_length_squared(edge)
                if lengthSquared > 0 {
                    let fraction = min(1, max(0, simd_dot(target - startPoint, edge) / lengthSquared))
                    let distance = simd_distance_squared(target, startPoint + fraction * edge)
                    if distance < bestDistance {
                        bestDistance = distance
                        best = from + fraction * (endProgress - from)
                    }
                    if fraction < 1 { break }
                }
                from = endProgress
                segment += direction
            }
        }
        setProgress(best)
    }

    func setProgress(_ value: Float) {
        progress = min(1, max(0, value))
        ball.position = point(at: progress)
    }

    /// Use the resting curve so the rail's animation never changes the volume on its own.
    var volume: Double {
        let height = (baseHeight(at: progress) + amplitude) / (2 * amplitude)
        return 0.05 + 0.55 * Double(height)
    }

    func animate(deltaTime: Float, reduceMotion: Bool) {
        let target = reduceMotion ? 0 : activityTarget
        activity += (target - activity) * (1 - exp(-deltaTime * 4))
        if activity < 0.002 {
            activity = 0
            if isSettled { return }
            isSettled = true
        } else {
            isSettled = false
        }
        wavePhase += deltaTime * 2 * .pi * (0.35 + 0.55 * activity)
        updateRail()
        ball.position = point(at: progress)
    }

    private func baseHeight(at progress: Float) -> Float {
        amplitude * sin(progress * waveCount * 2 * .pi)
    }

    private func vibration(at progress: Float) -> Float {
        let envelope = sin(progress * .pi)
        let main = sin(progress * 2 * .pi * 1.6 - wavePhase)
        let shimmer = 0.4 * sin(progress * 2 * .pi * 3.1 + wavePhase * 1.7)
        return activity * vibrationAmplitude * envelope * (main + shimmer) / 1.4
    }

    private func point(at progress: Float) -> SIMD3<Float> {
        [(progress - 0.5) * width, baseHeight(at: progress) + vibration(at: progress), 0]
    }

    private func makeRail() -> LowLevelMesh? {
        var descriptor = LowLevelMesh.Descriptor()
        descriptor.vertexAttributes = [
            .init(semantic: .position, format: .float3, offset: MemoryLayout<Vertex>.offset(of: \.position) ?? 0),
            .init(semantic: .normal, format: .float3, offset: MemoryLayout<Vertex>.offset(of: \.normal) ?? 16)
        ]
        descriptor.vertexLayouts = [.init(bufferIndex: 0, bufferStride: MemoryLayout<Vertex>.stride)]
        descriptor.indexType = .uint32
        descriptor.vertexCapacity = (steps + 1) * sides
        descriptor.indexCapacity = steps * sides * 6
        guard let mesh = try? LowLevelMesh(descriptor: descriptor) else { return nil }

        mesh.withUnsafeMutableIndices { raw in
            let indices = raw.bindMemory(to: UInt32.self)
            var cursor = 0
            let stride = UInt32(sides)
            for step in 0..<steps {
                for side in 0..<sides {
                    let current = UInt32(step * sides + side)
                    let adjacent = UInt32(step * sides + (side + 1) % sides)
                    for index in [current, adjacent, current + stride, adjacent, adjacent + stride, current + stride] {
                        indices[cursor] = index
                        cursor += 1
                    }
                }
            }
        }
        let bounds = BoundingBox(min: [-0.5, -0.4, -0.06], max: [0.5, 0.4, 0.06])
        mesh.parts.replaceAll([
            LowLevelMesh.Part(indexCount: steps * sides * 6, topology: .triangle, bounds: bounds)
        ])
        updateRail(mesh)
        return mesh
    }

    private func updateRail() {
        guard let railMesh else { return }
        updateRail(railMesh)
    }

    private func updateRail(_ railMesh: LowLevelMesh) {
        let depth = SIMD3<Float>(0, 0, 1)
        let epsilon: Float = 0.5 / Float(steps)
        railMesh.withUnsafeMutableBytes(bufferIndex: 0) { raw in
            let vertices = raw.bindMemory(to: Vertex.self)
            for step in 0...steps {
                let progress = Float(step) / Float(steps)
                let center = point(at: progress)
                let ahead = point(at: min(1, progress + epsilon))
                let behind = point(at: max(0, progress - epsilon))
                let tangent = ahead - behind
                let across = simd_normalize(SIMD3<Float>(-tangent.y, tangent.x, 0))
                for (side, direction) in ringDirections.enumerated() {
                    let normal = direction.x * across + direction.y * depth
                    vertices[step * sides + side] = Vertex(position: center + railRadius * normal, normal: normal)
                }
            }
        }
    }

}
