/// Nobody releases a key after the activation word, so a pause has to end the dictation.
package struct SpeechPause {
  package enum Decision { case finish, cancel }
  static let pause = 2.0
  static let patience = 6.0
  static let quiet = 0.12

  private var floor: Double?
  private var began: Double?
  private var spoke: Double?

  package init() {}

  /// Speech has to stand out from the noise of the room, which may change slowly.
  package mutating func record(_ level: Double, at time: Double) -> Decision? {
    let start = began ?? time
    began = start
    let noise = min(level, floor ?? level)
    floor = noise + (level - noise) * 0.002
    if level > max(Self.quiet, noise * 1.8) {
      spoke = time
      return nil
    }
    if let spoke { return time - spoke >= Self.pause ? .finish : nil }
    return time - start >= Self.patience ? .cancel : nil
  }
}
