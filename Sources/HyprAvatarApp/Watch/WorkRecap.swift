import Foundation
import HyprConfig
import HyprIPC

/// Tells what has happened in a project within a day. The words may leave this Mac, so they name nothing.
/// Everything else stands on the display.
struct WorkRecap {
  private static let day = 86_400.0
  /// As many as fit into one list.
  private static let limit = 8

  private let wall: ProjectWall
  private var text: AppText { wall.text }

  init(_ wall: ProjectWall) { self.wall = wall }

  /// The fields of avatar.deck.open. The talk turns its own pages and ends by itself.
  func deck(_ feeds: [WorkSource: WorkFeed], now: Date) -> Message? {
    guard let items = WorkLink.join(feeds)?.items else { return nil }
    let ages = wall.ages(feeds, now: now)
    let done = items.filter { $0.lane == .done }
    let reviewed = items.filter { now.timeIntervalSince($0.reviewed ?? .distantPast) < Self.day }
    let waiting = items.filter { $0.lane == .you }
    let failed = items.filter { $0.remark == .buildFailed }.count
    let counts: [Message] = [
      ["label": text("Done"), "value": done.count],
      ["label": text("New Reviews"), "value": reviewed.count],
      ["label": text("Waiting for You"), "value": waiting.count],
      ["label": text("Build failed"), "value": failed, "rating": failed > 0 ? "bad" : "good"],
    ]
    let isQuiet = done.isEmpty && reviewed.isEmpty
    let first: Message = [
      "card": ["title": wall.project, "tiles": counts, "text": Self.line(ages)],
      "say": isQuiet
        ? text("Nothing new has happened since yesterday.")
        : text("This has happened since yesterday."),
    ]
    let rest = [
      list(text("Done"), done, text("This work is finished."), ages),
      list(text("New Reviews"), reviewed, text("This has been reviewed."), ages),
      list(text("Waiting for You"), waiting, text("This is waiting for you."), ages),
    ]
    return ["autoplay": true, "slides": [first] + rest.compactMap(\.self)]
  }

  /// The tasks that changed last. Without any task there is nothing to tell.
  private func list(
    _ title: String, _ items: [WorkItem], _ words: String, _ ages: [String]
  ) -> Message? {
    guard !items.isEmpty else { return nil }
    let newest = items.sorted {
      $0.updated == $1.updated
        ? $0.id.compare($1.id, options: .numeric) == .orderedDescending : $0.updated > $1.updated
    }
    let card: Message = [
      "title": title, "items": newest.prefix(Self.limit).map(ProjectWall.short), "bullets": true,
      "text": Self.line(ages + wall.rest(items.count - Self.limit)),
    ]
    return ["card": card, "say": words]
  }

  private static func line(_ parts: [String]) -> String { parts.joined(separator: " · ") }
}
