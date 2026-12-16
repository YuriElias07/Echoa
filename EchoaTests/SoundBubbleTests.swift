import RealityKit
import Testing
@testable import Echoa

@MainActor
struct SoundBubbleTests {
    @Test func fourSealedLayersStartTogetherInFrontWithSeparateHitTargets() throws {
        let model = AppViewModel()
        let scene = SpatialScene()
        let entities = model.layers.map(scene.makeLayer)
        #expect(entities.count == 4)
        for (index, entity) in entities.enumerated() {
            #expect(!model.layers[index].isOn)
            #expect(entity.findEntity(named: "bubble-film") != nil)
            #expect(entity.components[PhysicsBodyComponent.self]?.isAffectedByGravity == false)
            #expect(entity.position.z < -1 && entity.position.z > -2)
            for other in entities.dropFirst(index + 1) {
                let separation = simd_distance(entity.position, other.position)
                #expect(separation > 2 * SoundBubble.radius && separation < 1)
            }
        }
    }

    @Test func pullingMovesTheBubbleWithoutStartingAudio() throws {
        let model = AppViewModel()
        let scene = SpatialScene()
        let layer = try #require(model.layers.first)
        let entity = scene.makeLayer(layer)
        scene.pullBubble(id: layer.id, displacement: [0.12, 0, 0])
        scene.animate(phase: 0, deltaTime: 1 / 60, reduceMotion: true)
        let motion = try #require(entity.components[PhysicsMotionComponent.self])
        #expect(motion.linearVelocity.x > 0)
        #expect(!model.layers[0].isOn)
    }

    @Test func switchingOffRestoresTheBubbleAtTheMovedPosition() throws {
        let model = AppViewModel()
        let scene = SpatialScene()
        let entities = model.layers.map(scene.makeLayer)
        let id = model.layers[3].id
        model.toggleLayer(id: id)
        #expect(!model.layers[3].isOn)
        model.layers[3].isAvailable = true
        model.toggleLayer(id: id)
        scene.update(layers: model.layers, resetCount: 0)
        let openingAngle = try #require(scene.pinwheel?.angle)
        #expect(model.layers.filter(\.isOn).map(\.id) == [id])
        #expect(openingAngle == 0)
        for _ in 0..<16 { scene.animate(phase: 0, deltaTime: 1 / 60, reduceMotion: false) }
        #expect(entities[3].findEntity(named: "bubble-film") == nil)
        #expect(entities[3].components[PhysicsBodyComponent.self] == nil)
        #expect(entities[3].components[CollisionComponent.self] != nil)
        #expect(entities[0].findEntity(named: "bubble-film") != nil)
        let moved = SIMD3<Float>(0.3, 1.1, -1.4)
        entities[3].position = moved
        model.toggleLayer(id: id)
        scene.update(layers: model.layers, resetCount: 0)
        #expect(!model.layers[3].isOn)
        #expect(entities[3].position == moved)
        let shell = try #require(entities[3].findEntity(named: "bubble-film"))
        #expect(shell.scale.x < 1)
        #expect(shell.components[OpacityComponent.self]?.opacity == 0)
        for _ in 0..<10 { scene.animate(phase: 0, deltaTime: 1 / 60, reduceMotion: false) }
        let opacity = try #require(shell.components[OpacityComponent.self]?.opacity)
        #expect(opacity > 0 && opacity < 1)
        #expect(shell.scale.x < 1)
        for _ in 0..<12 { scene.animate(phase: 0, deltaTime: 1 / 60, reduceMotion: false) }
        #expect(shell.scale == .one)
        #expect(shell.components[OpacityComponent.self] == nil)
        #expect(entities[3].components[PhysicsBodyComponent.self]?.isAffectedByGravity == false)
        #expect(scene.pinwheel?.angle == openingAngle)
        model.roomDidClose()
        #expect(model.layers.allSatisfy { !$0.isOn })
    }

    @Test func switchingDuringTheBurstReusesOneShellAndCanPlayAgain() throws {
        let model = AppViewModel()
        let scene = SpatialScene()
        let index = 3
        model.layers[index].isAvailable = true
        let entity = scene.makeLayer(model.layers[index])
        let shell = try #require(entity.findEntity(named: "bubble-film"))
        let pinwheel = try #require(scene.pinwheel)
        let initialAngle = pinwheel.angle
        for _ in 0..<4 {
            model.toggleLayer(id: model.layers[index].id)
            scene.update(layers: model.layers, resetCount: 0)
            scene.animate(phase: 0, deltaTime: 1 / 60, reduceMotion: false)
        }
        #expect(pinwheel.angle == initialAngle)
        #expect(entity.findEntity(named: "bubble-film") === shell)
        #expect(entity.children.filter { $0.name == shell.name }.count == 1)
        scene.animate(phase: 0, deltaTime: 1 / 60, reduceMotion: true)
        #expect(shell.scale == SIMD3<Float>(repeating: 1))
        #expect(shell.components[OpacityComponent.self] == nil)
        model.toggleLayer(id: model.layers[index].id)
        scene.update(layers: model.layers, resetCount: 0)
        scene.animate(phase: 0, deltaTime: 1 / 60, reduceMotion: true)
        #expect(model.layers[index].isOn)
        #expect(shell.parent == nil)
    }
}
