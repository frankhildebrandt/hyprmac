import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

/// The voices that the user has saved in ChatGPT. The file keeps them for the menu of the next launch.
final class OwnVoices: Sendable {
  private struct State {
    var list: [OwnVoice] = []
    var failure: String?
    var isLoading = false
    var isCreating = false
  }

  private let file: URL
  private let sound: SoundTool
  private let state = Mutex(State())

  init(file: URL, sound: @escaping SoundTool) {
    (self.file, self.sound) = (file, sound)
    let list = (try? Data(contentsOf: file)).flatMap {
      try? JSONDecoder().decode([OwnVoice].self, from: $0)
    }
    state.withLock { $0.list = list ?? [] }
  }

  var list: [OwnVoice] { state.withLock { $0.list } }

  /// The part of avatar.voice.list. Without Codex the other voices still count.
  var message: Message {
    state.withLock { state in
      var message: Message = ["ownVoices": state.list.map(\.message)]
      message["ownVoicesError"] = state.failure
      if state.isLoading { message["ownVoicesNote"] = "Still loading. Ask again in a few seconds." }
      return message
    }
  }

  /// Read the list anew and wait a moment for it. It goes on loading if that takes longer.
  func load(patience: Duration = .zero) {
    let isFirst = state.withLock { state in
      defer { state.isLoading = true }
      return !state.isLoading
    }
    if isFirst { DispatchQueue.global(qos: .userInitiated).async { [self] in fetch() } }
    let deadline = ContinuousClock.now + patience
    while ContinuousClock.now < deadline, state.withLock({ $0.isLoading }) {
      Thread.sleep(forTimeInterval: 0.02)
    }
  }

  private func fetch() {
    let result = Result { try all() }
    state.withLock { state in
      state.isLoading = false
      switch result {
      case .success(let list): (state.list, state.failure) = (list, nil)
      case .failure(let error): state.failure = error.localizedDescription
      }
    }
    if case .success(let list) = result { save(list) }
  }

  /// ChatGPT returns them page by page.
  private func all() throws -> [OwnVoice] {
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
    try state.withLock { state in
      guard !state.isCreating else {
        throw CommandError("ChatGPT is still saving another voice. Wait for its notice.")
      }
      state.isCreating = true
    }
    DispatchQueue.global(qos: .userInitiated).async { [self] in
      let result = Result {
        let answer = try SoundVoice.checked(sound("sound.create_voice", plan.order))
        guard let id = Self.id(in: answer) else {
          throw SoundVoice.failure("It is uncertain whether the voice was saved")
        }
        return OwnVoice(id: id, description: plan.description)
      }
      let list = state.withLock { state in
        state.isCreating = false
        if case .success(let voice) = result { state.list.insert(voice, at: 0) }
        return state.list
      }
      if case .success = result { save(list) }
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

  private func save(_ list: [OwnVoice]) {
    do { try JSONEncoder().encode(list).write(to: file, options: .atomic) } catch {
      NSLog("%@", error.localizedDescription)
    }
  }
}

extension OwnVoice {
  fileprivate init?(_ message: Message) {
    guard let id = message["voice_id"] as? String, Voice.isOwn(id) else { return nil }
    self.init(id: id, description: message["description"] as? String ?? id)
  }
}
