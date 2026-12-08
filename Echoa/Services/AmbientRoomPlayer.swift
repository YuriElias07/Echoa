import AVFoundation
import OSLog

/// The room tone: a plain stereo loop that starts with the app and ignores the 360 spatial audio.
/// Only the objects' sounds are placed in the room; this one plays the same wherever you look.
@MainActor
final class AmbientRoomPlayer {
    private static let volume: Float = 0.35
    private let logger = Logger(subsystem: "Echoa", category: "AmbientRoom")
    private var player: AVAudioPlayer?

    var isPlaying: Bool { player?.isPlaying ?? false }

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
