import AVFAudio
import RealityKit
import Synchronization

nonisolated protocol AudibleLoop: AnyObject, Sendable {
    func setAudible(_ value: Bool)
    func render(_ output: UnsafeMutablePointer<AudioBufferList>, frames: Int, ceiling: Float) -> OSStatus
}

/// Shared by the immersive and stereo players when they hand off the same loop.
nonisolated final class LayerAudioOutput: Sendable {
    let loop: any AudibleLoop
    private let outputScale: Float
    private let rendering = Atomic(false)

    // Four coherent object peaks sum to at most 0.6 before spatial processing,
    // leaving room for ambience (0.35) and avoiding a gain jump when a layer stops.
    static let peak: Float = 0.6 / 4

    init(_ loop: any AudibleLoop, outputScale: Float = 1) {
        self.loop = loop
        self.outputScale = outputScale
    }

    func render(_ output: UnsafeMutablePointer<AudioBufferList>, frames: Int) -> OSStatus {
        let buffers = UnsafeMutableAudioBufferListPointer(output)
        guard buffers.count == 1, buffers[0].mNumberChannels == 1, let data = buffers[0].mData,
              frames >= 0, frames <= Int(buffers[0].mDataByteSize) / MemoryLayout<Float>.stride else {
            silence(buffers)
            return kAudio_ParamError
        }
        // A stopping engine may still have an in-flight callback. The audio thread must never wait.
        guard !rendering.exchange(true, ordering: .acquiring) else {
            silence(buffers)
            return noErr
        }
        defer { rendering.store(false, ordering: .releasing) }
        let status = loop.render(output, frames: frames, ceiling: Self.peak)
        if status != noErr {
            silence(buffers)
        } else if outputScale != 1 {
            let samples = data.assumingMemoryBound(to: Float.self)
            for frame in 0..<frames { samples[frame] *= outputScale }
        }
        return status
    }

    private func silence(_ buffers: UnsafeMutableAudioBufferListPointer) {
        for buffer in buffers {
            if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
        }
    }

    func renderHandler() -> Audio.GeneratorRenderHandler {
        { @Sendable [self] _, _, frames, output in render(output, frames: Int(frames)) }
    }
}
