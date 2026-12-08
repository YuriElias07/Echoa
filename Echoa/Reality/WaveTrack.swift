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
    /// 0...1 while the arpeggiator plays (it grows with the cutoff); 0 keeps the string still.
    var activityTarget: Float = 0

    private let amplitude: Float = 0.13
    private let width: Float = 0.82
    private let waveCount: Float = 4.5
    private let railRadius: Float = 0.014
    private let steps = 240
    private let sides = 16
    private let vibrationAmplitude: Float = 0.075
    private let ringDirections: [SIMD2<Float>]

    private var railMesh: LowLevelMesh?
    private var progress: Float = 0.5
    private var activity: Float = 0
    private var wavePhase: Float = 0
    private var isSettled = false

    init() {
        let sideCount = sides
        ringDirections = (0..<sideCount).map { side in
            let angle = Float(side) / Float(sideCount) * 2 * .pi
            return SIMD2(cos(angle), sin(angle))
        }
        let trackMaterial = PhysicallyBasedMaterial.echoa(
            UIColor(red: 0.93, green: 0.72, blue: 0.52, alpha: 1), roughness: 0.34
        )
        let ballMaterial = PhysicallyBasedMaterial.echoa(
            UIColor(red: 0.96, green: 0.42, blue: 0.30, alpha: 1), roughness: 0.34
        )
        ball = ModelEntity(mesh: .generateSphere(radius: 0.047), materials: [ballMaterial])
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
        setProgress(0.5)
    }

    func progress(at point: SIMD3<Float>) -> Float {
        min(1, max(0, (point.x + width / 2) / width))
    }

    func setProgress(_ value: Float) {
        progress = min(1, max(0, value))
        ball.position = point(at: progress)
    }

    /// The cutoff comes from where the ball sits on the resting curve, not from the vibrating one,
    /// so the string moving never changes the sound by itself.
    var cutoff: Float {
        (baseHeight(at: progress) + amplitude) / (2 * amplitude)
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
        wavePhase += deltaTime * 2 * .pi * (0.7 + 1.3 * activity)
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
