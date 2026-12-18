import Foundation
import HyprBrowserControl
import HyprIPC
import HyprT3
import Observation

struct T3Entry<Item>: Identifiable {
  let id = UUID()
  let item: Item
  var key: String { id.uuidString }
}

/// Temporary keys are scoped to one connection and expire when its page is replaced.
@MainActor @Observable final class T3Catalog {
  var launched: T3Entry<T3ThreadID>?
  var projects: [T3Entry<T3Project>] = []
  var projectCursor: Int?
  var threads: [T3Entry<T3Thread>] = []
  var project: String?
  var threadCursor: Int?

  var listing: Message {
    let groups: [Message] = projects.map { ["key": $0.key, "title": $0.item.title] }
    let rows: [Message] = threads.map {
      [
        "key": $0.key, "title": $0.item.title, "state": $0.item.status,
        "readOnly": $0.item.readOnly,
      ]
    }
    var response: Message = [
      "projects": groups, "threads": rows, "moreProjects": projectCursor != nil,
      "moreThreads": threadCursor != nil,
    ]
    response["launched"] = launched?.key
    return response
  }

  func load(_ command: BrowserCommand, args: [String], on connection: T3Connection) throws {
    let next = args.last == "next"
    let invalid = CommandError("Unknown T3 project or page")
    switch command {
    case .launchT3:
      guard connection.capabilities?.canLaunch == true,
        let entry = projects.first(where: { $0.key == args[2] })
      else { throw invalid }
      launched = nil
      connection.run {
        let target = try await connection.client.launch(args[3], in: entry.item.id)
        self.launched = T3Entry(item: target)
      }
    case .projectsT3:
      let cursor = next ? projectCursor : nil
      guard !next || cursor != nil else { throw invalid }
      connection.run {
        let page = try await connection.client.projects(cursor: cursor)
        self.projects = page.items.map { T3Entry(item: $0) }
        self.projectCursor = page.nextCursor
        self.project = nil
        self.threads = []
        self.threadCursor = nil
      }
    case .threadsT3:
      guard let entry = projects.first(where: { $0.key == args[2] }) else { throw invalid }
      let cursor = next ? threadCursor : nil
      guard !next || (cursor != nil && project == entry.key) else { throw invalid }
      connection.run {
        let page = try await connection.client.threads(project: entry.item.id, cursor: cursor)
        self.threads = page.items.map { T3Entry(item: $0) }
        self.threadCursor = page.nextCursor
        self.project = entry.key
      }
    default: throw invalid
    }
  }
}
