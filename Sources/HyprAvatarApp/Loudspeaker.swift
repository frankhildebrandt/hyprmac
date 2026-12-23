import AVFAudio

/// Plays what the figure says, one text at a time.
@MainActor final class Loudspeaker {
  private var player: AVAudioPlayer?

  /// Another sound replaces the last one, a missing one only stops it.
  func play(_ sound: Data?) {
    player?.stop()
    player = nil
    guard let sound else { return }
    do {
      player = try AVAudioPlayer(data: sound)
      player?.play()
    } catch { NSLog("%@", error.localizedDescription) }
  }
}
