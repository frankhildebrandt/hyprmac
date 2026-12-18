import Foundation
import HyprIPC
import HyprT3
import Observation

@MainActor @Observable final class T3ViewState {
  enum Delivery: String { case pending, sent, unknown }
  var delivery: Delivery?
  var history: T3History?
}

@MainActor @Observable final class T3Connection {
  let catalog = T3Catalog()
  let client: any T3Client
  let endpoint: URL
  var views: [UUID: T3ViewState] = [:]
  var capabilities: T3Capabilities?
  private(set) var failure: T3Error?
  private var task: Task<Void, Never>?
  var busy: Bool { task != nil }

  init(client: any T3Client, endpoint: URL) {
    self.client = client
    self.endpoint = endpoint
  }

  func read(_ id: T3ThreadID, in view: T3ViewState, earlier: Bool) throws {
    let previous = earlier ? view.history : nil
    let cursor = previous?.earlierPosition
    guard !earlier || cursor != nil else { throw CommandError("No earlier messages") }
    run {
      let page = try await self.client.read(id, before: cursor)
      guard page.thread.id == id else { throw T3Error.invalidResponse }
      let messages = page.messages + (previous?.messages ?? [])
      guard Set(messages.map(\.position)).count == messages.count else {
        throw T3Error.invalidResponse
      }
      view.history = T3History(
        thread: page.thread, messages: messages, earlierPosition: page.earlierPosition)
    }
  }

  func send(_ message: String, to id: T3ThreadID, in view: T3ViewState) {
    view.delivery = .pending
    run {
      do {
        try await self.client.send(message, to: id)
        view.delivery = .sent
      } catch {
        view.delivery = .unknown
        throw error
      }
    }
  }

  func canSend(_ tab: UUID) -> Bool {
    capabilities?.canSend == true && views[tab]?.history?.thread.readOnly == false
  }

  func run(_ operation: @escaping @MainActor () async throws -> Void) {
    failure = nil
    task = Task {
      defer { task = nil }
      do {
        try Task.checkCancellation()
        try await operation()
      } catch {
        failure = error as? T3Error ?? .unavailable
        if failure == .disconnected { capabilities = nil }
      }
    }
  }

  func disconnect() {
    task?.cancel()
    Task { await client.disconnect() }
  }
}
