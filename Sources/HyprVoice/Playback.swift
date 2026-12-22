/// The device instance identifies the output that was active when dictation began.
@MainActor package protocol PlaybackOutput: AnyObject {
  var volume: Float? { get }
  func setVolume(_ value: Float) -> Bool
}

@MainActor package final class Playback {
  package var dampen: (Float) -> (@MainActor () -> Void)? = { _ in nil }
  package var output: () -> (any PlaybackOutput)? = { nil }
  package var transport: MediaTransport?
  private var pending: Task<Void, Never>?
  private var restore: (@MainActor () -> Void)?

  func begin(_ profile: VoiceProfile) -> (@MainActor () -> Void)? {
    pending?.cancel()
    guard profile.playback != .off else { return nil }
    guard profile.playback == .pause, let transport else { return lower(profile.playbackVolume) }
    pending = Task { [weak self] in
      let player = await transport.read()
      guard let self, !Task.isCancelled else { return }
      if let player, player.pid > 0 {
        if player.state == MediaTransport.paused { return }
        if player.state == MediaTransport.playing, transport.send(MediaTransport.pause) {
          restore = { [weak self] in
            self?.pending = Task { await transport.resume(player.pid) }
          }
          return
        }
      }
      restore = lower(profile.playbackVolume)
    }
    return { [weak self] in
      self?.pending?.cancel()
      self?.restore?()
      self?.restore = nil
    }
  }

  private func lower(_ fraction: Double) -> (@MainActor () -> Void)? {
    guard (0..<1).contains(fraction) else { return nil }
    if let release = dampen(Float(fraction)) { return release }
    guard let device = output(), let original = device.volume, original > 0, original <= 1
    else { return nil }
    let target = original * Float(fraction)
    guard target < original, device.setVolume(target) else { return nil }
    // Some devices round to hardware steps. Others still report the old value on first read.
    let readback = device.volume ?? target
    guard (0...original).contains(readback) else { return nil }
    let applied = readback == original ? target : readback
    return {
      guard device.volume == applied else { return }
      _ = device.setVolume(original)
    }
  }
}
