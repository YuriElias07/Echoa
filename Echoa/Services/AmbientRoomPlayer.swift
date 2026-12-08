import AVFoundation
import OSLog

/// Room tone that belongs to the app, not to the immersive scene: it starts when the app opens
/// and keeps looping through the window and the immersive space.
@MainActor
final class AmbientRoomPlayer {
    private static let volume: Float = 0.35
    private let logger = Logger(subsystem: "Echoa", category: "AmbientRoom")
    private var player: AVAudioPlayer?

    @discardableResult
    func start() -> Bool {
        if let player {
            return player.isPlaying || player.play()
        }
        guard let url = Bundle.main.url(forResource: "ambient-room", withExtension: "mp3") else {
            logger.error("ambient-room.mp3 não está no bundle")
            return false
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = Self.volume
            player.prepareToPlay()
            self.player = player
            return player.play()
        } catch {
            logger.error("Falha ao tocar o ambiente da sala: \(error.localizedDescription)")
            return false
        }
    }
}
