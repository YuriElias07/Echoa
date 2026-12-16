import RealityKit
import Testing
@testable import Echoa

@MainActor
struct WaveDragTests {
    @Test func hoverTravelIsShortAndPointsAlongTheRail() {
        let track = WaveTrack()
        for step in 0...100 {
            track.setProgress(Float(step) / 100)
            let delta = track.hintTravel
            #expect(simd_length(delta) <= 0.0241)
            #expect(track.progress <= 0.5 ? delta.x > 0 : delta.x < 0)
            if step == 50 {
                #expect(delta.y < 0 && delta.y > -0.01)
            }
        }
    }

    @Test func eachActiveInstrumentHasItsOwnStableHoverGroup() async throws {
        let scene = SpatialScene()
        await scene.loadInteractionHints(reduceMotion: false)
        var layers = AppViewModel().layers
        let roots = layers.map(scene.makeLayer)
        let balance = try #require(scene.balance)
        let wave = try #require(scene.waveTrack)
        let reverse = try #require(scene.reverse)
        let pinwheel = try #require(scene.pinwheel)
        let parts = [[balance.ball], [wave.ball], [reverse.slider], pinwheel.blades]
        #expect(pinwheel.blades.count == 3)
        let volume = wave.volume
        let progress = wave.progress
        for index in layers.indices { layers[index].isOn = true }
        scene.update(layers: layers, resetCount: 0)
        let groups = try roots.map { root in
            try #require(root.components[HoverEffectComponent.self]?.hoverEffect.groupID)
        }
        #expect(Set(groups).count == 4)
        for (index, targets) in parts.enumerated() {
            for target in targets {
                #expect(target.components[HoverEffectComponent.self]?.hoverEffect.groupID == groups[index])
                let material = try #require(target.model?.materials.first as? ShaderGraphMaterial)
                guard case .float(1) = material.getParameter(name: "enabled") else {
                    Issue.record("Expected an enabled hover material")
                    return
                }
            }
        }
        for _ in 0..<60 {
            scene.update(layers: layers, resetCount: 0)
            scene.animate(phase: 0, deltaTime: 1 / 60, reduceMotion: false)
        }
        for (index, root) in roots.enumerated() {
            #expect(root.components[HoverEffectComponent.self]?.hoverEffect.groupID == groups[index])
            #expect(root.components.has(CollisionComponent.self))
            #expect(root.components.has(InputTargetComponent.self))
        }
        #expect(wave.progress == progress)
        #expect(wave.volume == volume)
        #expect(pinwheel.angle == 0)
    }

    @Test func pinchAndReducedMotionSuppressTheCueWithoutRestartingHover() async throws {
        let scene = SpatialScene()
        await scene.loadInteractionHints(reduceMotion: false)
        var layer = try #require(AppViewModel().layers.first { $0.id == 1 })
        let root = scene.makeLayer(layer)
        let wave = try #require(scene.waveTrack)
        func enabled() throws -> Float {
            let material = try #require(wave.ball.model?.materials.first as? ShaderGraphMaterial)
            guard case .float(let value) = material.getParameter(name: "enabled") else {
                Issue.record("Missing enabled parameter")
                return -1
            }
            return value
        }
        #expect(try enabled() == 0)
        #expect(wave.ball.components[InputTargetComponent.self]?.isEnabled == false)
        layer.isOn = true
        scene.update(layers: [layer], resetCount: 0)
        let group = try #require(root.components[HoverEffectComponent.self]?.hoverEffect.groupID)
        #expect(try enabled() == 1)
        #expect(wave.ball.components[InputTargetComponent.self]?.isEnabled == true)
        scene.heldLayer = layer.id
        #expect(try enabled() == 0)
        wave.drag(by: [0.02, -0.01, 0])
        let dragged = wave.progress
        #expect(dragged > 0.5)
        scene.heldLayer = nil
        #expect(try enabled() == 1)
        #expect(root.components[HoverEffectComponent.self]?.hoverEffect.groupID == group)
        scene.animate(phase: 0, deltaTime: 1 / 60, reduceMotion: true)
        #expect(try enabled() == 0)
        #expect(wave.progress == dragged)
        layer.isOn = false
        scene.update(layers: [layer], resetCount: 0)
        #expect(wave.ball.components[InputTargetComponent.self]?.isEnabled == false)
        #expect(!wave.ball.components.has(HoverEffectComponent.self))
        #expect(root.components.has(HoverEffectComponent.self))
    }

    @Test func verticalDragsFollowTheLocalSlopeAndChangeVolume() {
        let track = WaveTrack()
        for initial: Float in [0.22, 0.33] {
            track.setProgress(initial)
            let before = track.volume
            track.drag(by: [0, 0.025, 0])
            #expect(track.volume > before)
            #expect(abs(track.progress - initial) < 0.05)
            let after = track.volume
            track.drag(by: [0, -0.025, 0])
            #expect(track.volume < after)
        }
    }

    @Test func canTraceMultipleCrestsAndValleysInBothDirections() {
        let rail = WaveTrack()
        let follower = WaveTrack()
        rail.setProgress(0)
        follower.setProgress(0)
        let steps = Array(1...240) + Array((0..<240).reversed())
        for step in steps {
            let previous = rail.ball.position
            let progress = Float(step) / 240
            rail.setProgress(progress)
            follower.drag(by: rail.ball.position - previous)
            #expect(abs(follower.progress - progress) < 0.001)
        }
    }
}
