import RealityKit
import simd

/// Both the gesture and the sound layer roots are in scene coordinates.
struct TwoHandPose {
    private let midpoint: SIMD3<Float>
    private let direction: SIMD3<Float>?
    private let usesHandTracking: Bool

    init(left: SIMD3<Float>, right: SIMD3<Float>,
         leftHand: SIMD3<Float>? = nil, rightHand: SIMD3<Float>? = nil) {
        midpoint = (left + right) * 0.5
        // Indirect pinches can target the same point even when the hands are apart.
        let span: SIMD3<Float>
        if let leftHand, let rightHand {
            span = rightHand - leftHand
            usesHandTracking = true
        } else {
            span = right - left
            usesHandTracking = false
        }
        let length = simd_length(span)
        direction = length.isFinite && length >= 0.05 ? span / length : nil
    }

    func applyingChange(from previous: Self, to transform: Transform) -> Transform {
        var result = transform
        result.translation += midpoint - previous.midpoint
        // Re-anchor after tracking changes or a hand crossing to avoid sudden flips.
        guard usesHandTracking == previous.usesHandTracking,
              let start = previous.direction, let direction,
              simd_dot(start, direction) > -0.95 else { return result }
        let turn = simd_quatf(from: start, to: direction)
        result.rotation = simd_normalize(turn * transform.rotation)
        return result
    }
}
