import Foundation
import HyprConfig
import HyprIPC

/// Draws the work of a project as a card with one lane for everybody who has to act.
struct ProjectWall {
  private static let textLimit = 60
  private static let faded = "#8a94a3"

  let project: String
  let text: AppText

  /// The fields of avatar.display.set. The figure points at the news.
  func display(
    _ report: WorkReport, taken: Date, now: Date, isStale: Bool, news: String?
  ) -> Message {
    let chosen = WorkChoice.from(report.items, news: news)
    let hidden = report.items.count - chosen.count + report.omitted
    var caption: [String] = []
    if isStale { caption.append(text("No current data from %@", "GitHub")) }
    caption.append(text("As of %@", time(taken, now: now)))
    if hidden > 0 { caption.append(text("%@ more not shown", String(hidden))) }
    var card: Message = ["title": project, "text": caption.joined(separator: " · ")]
    if chosen.isEmpty {
      (card["items"], card["bullets"]) = ([text("Nothing open")], true)
    } else {
      card["board"] = [
        "lanes": WorkItem.Lane.allCases.map(name),
        "entries": chosen.map { entry($0, isStale: isStale) },
      ]
    }
    if isStale { card["accent"] = Self.faded }
    return ["card": card, "focus": chosen.firstIndex { $0.id == news }.map { $0 + 1 } ?? 0]
  }

  /// The first answer has not arrived, so there is nothing to show yet.
  var unknown: Message {
    ["card": ["title": project, "text": text("No current data from %@", "GitHub")]]
  }

  /// Old news has no colour, so that nobody takes it for the current state.
  private func entry(_ item: WorkItem, isStale: Bool) -> Message {
    var entry: Message = ["text": Self.short(item), "lane": name(item.lane)]
    entry["note"] = item.remark.map(note)
    entry["rating"] = isStale ? nil : rating(item)
    return entry
  }

  /// The number and the words that tell the tasks apart, without a prefix such as fix(ldap).
  private static func short(_ item: WorkItem) -> String {
    let title = item.title.trimmingPrefix(/[a-z]+(\([^)]*\))?!?: +(?=\S)/)
    let text = "\(item.id) \(title)".trimmingCharacters(in: .whitespaces)
    return text.count > textLimit ? text.prefix(textLimit - 1) + "…" : text
  }

  /// Older news also needs its day.
  private func time(_ date: Date, now: Date) -> String {
    let isToday = Calendar.current.isDate(date, inSameDayAs: now)
    return date.formatted(
      Date.FormatStyle(
        date: isToday ? .omitted : .abbreviated, time: .shortened, locale: text.locale))
  }

  private func name(_ lane: WorkItem.Lane) -> String {
    switch lane {
    case .progress: text("In Progress")
    case .review: text("In Review")
    case .you: text("Waiting for You")
    case .done: text("Done")
    }
  }

  private func note(_ remark: WorkItem.Remark) -> String {
    switch remark {
    case .buildFailed: text("Build failed")
    case .conflict: text("Merge conflict")
    case .changesRequested: text("Changes requested")
    case .reviewRequested: text("Your review is requested")
    case .building: text("Build is running")
    case .approved: text("Approved")
    case .ready: text("Ready to merge")
    }
  }

  private func rating(_ item: WorkItem) -> String? {
    switch item.remark {
    case .buildFailed: "bad"
    case .conflict, .changesRequested: "warning"
    case .approved, .ready: "good"
    case .reviewRequested, .building: nil
    case nil: item.lane == .done ? "good" : nil
    }
  }
}
