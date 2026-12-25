import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

/// The voices in one account of the user. The file keeps them for the menu of the next launch.
final class SavedVoices: Sendable {
  private struct State {
    var list: [OwnVoice] = []
    var failure: String?
    var isLoading = false
  }

  private let file: URL
  private let fetch: @Sendable () throws -> [OwnVoice]
  private let state = Mutex(State())

  init(file: URL, fetch: @escaping @Sendable () throws -> [OwnVoice]) {
    (self.file, self.fetch) = (file, fetch)
    let list = (try? Data(contentsOf: file)).flatMap {
      try? JSONDecoder().decode([OwnVoice].self, from: $0)
    }
    state.withLock { $0.list = list ?? [] }
  }

  var list: [OwnVoice] { state.withLock { $0.list } }

  /// The part of avatar.voice.list under this name. After a failure the voices of the other accounts still count.
  func message(as name: String) -> Message {
    state.withLock { state in
      var message: Message = [name: state.list.map(\.message)]
      message[name + "Error"] = state.failure
      if state.isLoading { message[name + "Note"] = "Still loading. Ask again in a few seconds." }
      return message
    }
  }

  /// Read the list anew in the background.
  func load() {
    let isFirst = state.withLock { state in
      defer { state.isLoading = true }
      return !state.isLoading
    }
    if isFirst { DispatchQueue.global(qos: .userInitiated).async { [self] in update() } }
  }

  /// It goes on loading if that takes longer.
  func wait(until deadline: ContinuousClock.Instant) {
    while ContinuousClock.now < deadline, state.withLock({ $0.isLoading }) {
      Thread.sleep(forTimeInterval: 0.02)
    }
  }

  func add(_ voice: OwnVoice) {
    save(
      state.withLock {
        $0.list.insert(voice, at: 0)
        return $0.list
      })
  }

  private func update() {
    let result = Result { try fetch() }
    state.withLock { state in
      state.isLoading = false
      switch result {
      case .success(let list): (state.list, state.failure) = (list, nil)
      case .failure(let error): state.failure = error.localizedDescription
      }
    }
    if case .success(let list) = result { save(list) }
  }

  private func save(_ list: [OwnVoice]) {
    do { try JSONEncoder().encode(list).write(to: file, options: .atomic) } catch {
      NSLog("%@", error.localizedDescription)
    }
  }
}
