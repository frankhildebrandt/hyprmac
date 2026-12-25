import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

/// The voices that the user has saved in ChatGPT.
final class OwnVoices: Sendable {
  let saved: SavedVoices
  private let sound: SoundTool
  private let isCreating = Mutex(false)

  init(file: URL, sound: @escaping SoundTool) {
    self.sound = sound
    saved = SavedVoices(file: file) { try Self.all(sound) }
  }

  /// ChatGPT returns them page by page.
  private static func all(_ sound: SoundTool) throws -> [OwnVoice] {
    var (list, after) = ([OwnVoice](), String?.none)
    repeat {
      let page = try SoundVoice.checked(
        sound("sound.list_voices", after.map { ["after": $0] } ?? [:]))
      let content = page["structuredContent"] as? Message
      guard let voices = content?["voices"] as? [Message] else {
        throw SoundVoice.failure("The answer holds no voices")
      }
      list += voices.compactMap(OwnVoice.init)
      let next = content?["next_after"] as? String
      after = next == after ? nil : next
    } while after != nil
    return list
  }

  /// Save a new voice, one at a time. An uncertain attempt is never repeated, because nobody could delete a double.
  func create(
    _ plan: VoicePlan, done: @escaping @Sendable (Result<OwnVoice, any Error>) -> Void
  ) throws {
    try isCreating.withLock {
      guard !$0 else {
        throw CommandError("ChatGPT is still saving another voice. Wait for its notice.")
      }
      $0 = true
    }
    DispatchQueue.global(qos: .userInitiated).async { [self] in
      let result = Result {
        let answer = try SoundVoice.checked(sound("sound.create_voice", plan.order))
        guard let id = Self.id(in: answer) else {
          throw SoundVoice.failure("It is uncertain whether the voice was saved")
        }
        return OwnVoice(id: id, description: plan.description)
      }
      if case .success(let voice) = result { saved.add(voice) }
      isCreating.withLock { $0 = false }
      done(result)
    }
  }

  private static func id(in answer: Message) -> String? {
    let id = (answer["structuredContent"] as? Message)?["voice_id"] as? String
    return id
      ?? SoundVoice.texts(in: answer).lazy
      .compactMap { $0.firstMatch(of: /voice_[A-Za-z0-9_\-]+/).map { String($0.output) } }
      .first { $0 != "voice_id" }
  }
}

extension OwnVoice {
  fileprivate init?(_ message: Message) {
    guard let id = message["voice_id"] as? String, Voice.isOwn(id) else { return nil }
    self.init(id: id, description: message["description"] as? String ?? id)
  }
}
