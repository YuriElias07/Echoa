import SwiftUI

struct OnboardingBalanceMotion: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let pine = Color(red: 36 / 255, green: 87 / 255, blue: 71 / 255)
    private let clay = Color(red: 186 / 255, green: 80 / 255, blue: 56 / 255)

    private struct Pose {
        var ballX = 0.0
        var ballY = 0.0
        var barRotation = 0.0
    }

    var body: some View {
        if reduceMotion {
            illustration(Pose())
        } else {
            KeyframeAnimator(initialValue: Pose(), repeating: true) { pose in
                illustration(pose)
            } keyframes: { _ in
                KeyframeTrack(\.ballX) {
                    MoveKeyframe(0)
                    LinearKeyframe(0, duration: 0.24)
                    LinearKeyframe(-42, duration: 0.34, timingCurve: .easeIn)
                    LinearKeyframe(-107, duration: 0.36)
                    LinearKeyframe(-126, duration: 0.18, timingCurve: .easeOut)
                    LinearKeyframe(-126, duration: 0.88)
                }
                KeyframeTrack(\.ballY) {
                    MoveKeyframe(0)
                    LinearKeyframe(0, duration: 0.24)
                    LinearKeyframe(-1, duration: 0.34, timingCurve: .easeIn)
                    LinearKeyframe(8, duration: 0.36)
                    LinearKeyframe(12, duration: 0.18, timingCurve: .easeOut)
                    LinearKeyframe(12, duration: 0.88)
                }
                KeyframeTrack(\.barRotation) {
                    MoveKeyframe(0)
                    LinearKeyframe(0, duration: 0.24)
                    LinearKeyframe(-1.5, duration: 0.34, timingCurve: .easeIn)
                    LinearKeyframe(-8, duration: 0.36, timingCurve: .easeInOut)
                    LinearKeyframe(-7, duration: 0.18, timingCurve: .easeOut)
                    LinearKeyframe(-7, duration: 0.88)
                }
            }
        }
    }

    private func illustration(_ pose: Pose) -> some View {
        Canvas { context, size in
            // Coordinates match the 484 × 384 SVG beneath these two moving shapes.
            var artwork = context
            artwork.scaleBy(x: size.width / 484, y: size.height / 384)

            var bar = artwork
            bar.translateBy(x: 242.5, y: 203.5)
            bar.rotate(by: .degrees(pose.barRotation))
            let rail = Path { path in
                path.move(to: CGPoint(x: -139.5, y: 13.5))
                path.addLine(to: CGPoint(x: 139.5, y: -13.5))
            }
            bar.stroke(rail, with: .color(pine), style: .init(lineWidth: 19, lineCap: .round))

            let ball = Path(ellipseIn: CGRect(x: 267 + pose.ballX, y: 118 + pose.ballY, width: 78, height: 78))
            artwork.fill(ball, with: .color(clay))
        }
    }
}
