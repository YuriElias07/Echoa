import RealityKit

/// A loop that a render thread can fade in and out.
nonisolated protocol AudibleLoop: AnyObject, Sendable {
    func setAudible(_ value: Bool)
    func renderHandler() -> Audio.GeneratorRenderHandler
}
