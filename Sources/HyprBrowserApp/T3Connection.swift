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
  var outstanding: T3Write?
  var receipt: T3Receipt?
  private(set) var search = T3Search()
  private(set) var catalog = T3Catalog()
  private(set) var canResume = false
  let client: any T3Client
  let endpoint: URL
  let desktop: T3Desktop?
  var views: [UUID: T3ViewState] = [:]
  var capabilities: T3Capabilities?
  private(set) var failure: T3Error?
  private var task: Task<Void, Never>?
  var busy: Bool { task != nil }

  init(client: any T3Client, endpoint: URL, desktop: T3Desktop?) {
    self.client = client
    self.endpoint = endpoint
    self.desktop = desktop?.endpoint.absoluteString == endpoint.absoluteString ? desktop : nil
  }

  func matches(_ desktop: T3Desktop) -> Bool {
    self.desktop == desktop
  }

  func refreshSearch(on desktop: T3Desktop, at now: ContinuousClock.Instant = .now) {
    guard matches(desktop), capabilities != nil else { return }
    search.refresh(on: self, at: now)
  }

  func connect() {
    run {
      self.capabilities = try await self.client.connect()
      self.canResume = false
    }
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

  func canSend(_ tab: UUID) -> Bool {
    outstanding == nil && capabilities?.canSend == true
      && views[tab]?.history?.thread.readOnly == false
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
      }
      if failure == .disconnected || capabilities == nil { await endSession() }
    }
  }

  /// Finish any pending delivery before reconciling its receipt with the remaining grant.
  func searchDisconnected() {
    capabilities = nil
    failure = .disconnected
    guard !busy else { return }
    task = Task {
      await endSession()
      task = nil
    }
  }

  /// A failed reconnect can revoke the grant even when the error is a transport failure.
  private func endSession() async {
    invalidateSearch()
    capabilities = nil
    views.removeAll()
    catalog = T3Catalog()
    canResume = await client.canResume
    if !canResume {
      outstanding = nil
      receipt = nil
    }
  }

  private func invalidateSearch() {
    search.cancel()
    search = T3Search()
  }

  func disconnect() {
    invalidateSearch()
    task?.cancel()
    Task { await client.disconnect() }
  }
}
