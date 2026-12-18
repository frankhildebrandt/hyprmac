import Foundation
import HyprBrowserKit
import HyprIPC
import HyprT3
import Observation

struct T3Match: Identifiable, Sendable {
  let id: UUID
  let thread: T3WebThread
  let title: String
  let project: String

  var message: Message { ["key": id.uuidString, "title": title, "project": project] }
}

@MainActor @Observable final class T3Search {
  private(set) var items: [T3Match] = []
  private(set) var partial = false
  private(set) var failure: T3Error?
  private var loaded: ContinuousClock.Instant?
  private var task: Task<Void, Never>?
  var loading: Bool { task != nil }

  func cancel() { task?.cancel() }

  func matches(_ input: String) -> [T3Match] {
    let query =
      SearchEngine.threadQuery(input) ?? input.trimmingCharacters(in: .whitespacesAndNewlines)
    let matches = items.lazy.filter {
      query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)
        || $0.project.localizedCaseInsensitiveContains(query)
    }
    return Array(matches.prefix(6))
  }

  func response(_ query: String) -> Message {
    if loading { return ["state": "loading", "threads": [Message]()] }
    let state = failure == nil ? "ready" : "failed"
    return ["state": state, "partial": partial, "threads": matches(query).map(\.message)]
  }

  func refresh(on connection: T3Connection, at now: ContinuousClock.Instant = .now) {
    guard let desktop = connection.desktop, !loading, connection.capabilities != nil else { return }
    if let loaded, loaded.duration(to: now) < .seconds(60) { return }
    task = Task {
      defer { task = nil }
      do {
        let results = try await Self.load(connection.client, on: desktop, previous: items)
        try Task.checkCancellation()
        items = results.items
        partial = results.partial
        failure = nil
      } catch {
        guard !Task.isCancelled else { return }
        items = []
        partial = false
        failure = error as? T3Error ?? .unavailable
        if failure == .disconnected { connection.searchDisconnected() }
      }
      loaded = .now
    }
  }

  @concurrent private static func load(
    _ client: any T3Client, on desktop: T3Desktop, previous: [T3Match]
  ) async throws
    -> (items: [T3Match], partial: Bool)
  {
    let projects = try await pages(client.projects)
    let names = Dictionary(
      projects.items.map { ($0.id.projectID, $0.title) }, uniquingKeysWith: { first, _ in first })
    let summaries = try await pages(client.threadSummaries)
    let ids = Dictionary(uniqueKeysWithValues: previous.map { ($0.thread, $0.id) })
    var seen = Set<T3WebThread>()
    var partial = projects.partial || summaries.partial
    let matches: [T3Match] = summaries.items.compactMap { row in
      guard row.thread.address(on: desktop) != nil else {
        partial = true
        return nil
      }
      guard seen.insert(row.thread).inserted else { return nil }
      return T3Match(
        id: ids[row.thread] ?? UUID(), thread: row.thread,
        title: row.title, project: names[row.projectID] ?? row.projectID)
    }
    return (matches, partial)
  }

  private nonisolated static func pages<Item>(
    _ fetch: (Int?) async throws -> T3Page<Item>
  ) async throws -> (items: [Item], partial: Bool) {
    var items: [Item] = []
    var partial = false
    var cursor: Int?
    for _ in 0..<10 {
      try Task.checkCancellation()
      let page = try await fetch(cursor)
      partial = partial || page.hasOmissions || page.items.count > 100
      items.append(contentsOf: page.items.prefix(100))
      guard let next = page.nextCursor else { return (items, partial) }
      guard next > (cursor ?? 0) else { break }
      cursor = next
    }
    return (items, true)
  }
}
