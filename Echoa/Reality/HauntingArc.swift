import RealityKit
import UIKit
import simd

/// An orange arc with a ball that slides along it. Moving the ball up plays the sound,
/// moving it down plays the sound backwards, and holding it still keeps it quiet.
@MainActor
final class HauntingArc {
    let root = Entity()
    private let ball: ModelEntity
    private let start = SIMD2<Float>(0.0, -0.34)
    private let control = SIMD2<Float>(0.30, 0.04)
    private let end = SIMD2<Float>(-0.12, 0.34)
    private let range: ClosedRange<Float> = 0.08...0.88
    /// How far the ball travels for each bit of hand travel along the arc.
    static let dragGain: Float = 3
    /// Smaller moves than this are treated as hand tracking jitter, not as a direction.
    /// It scales with `dragGain`, so the hand still has to move about 3 mm before the sound starts.
    private let deadband: Float = 0.004 * HauntingArc.dragGain
    private let idleSeconds = 0.12

    private(set) var progress: Float = 0.5
    /// 1 while the ball goes up, -1 while it goes down, 0 once it stops.
    private(set) var direction = 0
    private var anchor: Float = 0.5
    private var now = 0.0
    private var lastMove = 0.0

    init() {
        func paint(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, roughness: Float) -> PhysicallyBasedMaterial {
            .echoa(UIColor(red: red, green: green, blue: blue, alpha: 1), roughness: roughness)
        }
        let orange = paint(0.96, 0.52, 0.12, roughness: 0.32)
        let green = paint(0.40, 0.72, 0.62, roughness: 0.5)
        let gray = paint(0.62, 0.64, 0.64, roughness: 0.55)
        let yellow = paint(0.98, 0.86, 0.30, roughness: 0.4)
        let red = paint(0.88, 0.18, 0.16, roughness: 0.34)
        let blue = paint(0.08, 0.22, 0.62, roughness: 0.3)

        ball = ModelEntity(mesh: .generateCylinder(height: 0.03, radius: 0.058), materials: [blue])
        ball.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        ball.name = "haunting-ball"

        let curve = (0...96).map { point(at: Float($0) / 96) }
        if let mesh = TubeMesh.make(points: curve, radius: 0.022) {
            root.addChild(ModelEntity(mesh: mesh, materials: [orange]))
        }
        let ringCenter = point(at: 0.58) + [0.03, 0, 0]
        let ring = (0...32).map { step -> SIMD3<Float> in
            let angle = Float(step) / 32 * 2 * .pi
            return ringCenter + [0.03 * cos(angle), 0.03 * sin(angle), 0]
        }
        if let mesh = TubeMesh.make(points: ring, radius: 0.006, sides: 8) {
            root.addChild(ModelEntity(mesh: mesh, materials: [red]))
        }

        let wedge = ModelEntity(mesh: .generateBox(size: [0.20, 0.06, 0.14], cornerRadius: 0.006), materials: [green])
        wedge.position = [0.0, -0.375, 0]
        root.addChild(wedge)
        let slab = ModelEntity(mesh: .generateBox(size: [0.20, 0.012, 0.14]), materials: [gray])
        slab.position = [0.0, -0.339, 0]
        root.addChild(slab)

        let cone = ModelEntity(mesh: .generateCone(height: 0.075, radius: 0.05), materials: [red])
        cone.position = [end.x - 0.01, end.y + 0.075, 0]
        cone.orientation = simd_quatf(angle: .pi, axis: [0, 0, 1])
        root.addChild(cone)
        let box = ModelEntity(mesh: .generateBox(size: [0.13, 0.07, 0.06], cornerRadius: 0.006), materials: [yellow])
        box.position = [end.x - 0.01, end.y + 0.15, 0]
        root.addChild(box)

        root.addChild(ball)
        ball.position = point(at: progress)
    }

    /// The closest spot on the arc to a point in the object's own space, within where the ball can go.
    func progress(at local: SIMD3<Float>) -> Float {
        min(range.upperBound, max(range.lowerBound, closestParameter(to: local)))
    }

    /// Where the ball goes when the hand moved from `start` to `current` while the ball sat at `initial`.
    /// The ball covers `dragGain` times the distance the hand covered along the arc.
    func progress(dragging start: SIMD3<Float>, to current: SIMD3<Float>, from initial: Float) -> Float {
        let handTravel = closestParameter(to: current) - closestParameter(to: start)
        return min(range.upperBound, max(range.lowerBound, initial + handTravel * Self.dragGain))
    }

    private func closestParameter(to local: SIMD3<Float>) -> Float {
        var best: (distance: Float, parameter: Float) = (.infinity, 0)
        for step in 0...96 {
            let candidate = Float(step) / 96
            let distance = simd_distance(point(at: candidate), [local.x, local.y, 0])
            if distance < best.distance { best = (distance, candidate) }
        }
        return best.parameter
    }

    func setProgress(_ value: Float) {
        progress = min(range.upperBound, max(range.lowerBound, value))
        ball.position = point(at: progress)
        let travelled = progress - anchor
        if abs(travelled) >= deadband {
            direction = travelled > 0 ? 1 : -1
            anchor = progress
            lastMove = now
        }
    }

    /// Call every frame with a steadily increasing time so the ball falls quiet when it stops.
    func animate(time: Double) {
        now = time
        if direction != 0, now - lastMove > idleSeconds { direction = 0 }
    }

    private func point(at progress: Float) -> SIMD3<Float> {
        let inverse = 1 - progress
        let value = inverse * inverse * start + 2 * inverse * progress * control + progress * progress * end
        return [value.x, value.y, 0]
    }
}
