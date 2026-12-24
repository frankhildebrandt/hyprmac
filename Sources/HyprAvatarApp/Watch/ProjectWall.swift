import Foundation
import HyprConfig
import HyprIPC

/// Draws the work of a project as a card with one lane for everybody who has to act.
struct ProjectWall {
  private static let textLimit = 60
  private static let noteLimit = 40
  private static let faded = "#8a94a3"

  let project: String
  let text: AppText

  /// The fields of avatar.display.set. The figure points at the news.
  func display(_ feeds: [WorkSource: WorkFeed], now: Date) -> Message {
    var card: Message = ["title": project]
    if feeds.values.allSatisfy(\.isStale) { card["accent"] = Self.faded }
    let reports = feeds.compactMapValues(\.last?.report)
    guard !reports.isEmpty else {
      card["text"] = ages(feeds, now: now).joined(separator: " · ")
      return ["card": card]
    }
    let report = WorkLink.join(
      reports[.jira] ?? WorkReport(), reports[.github] ?? WorkReport())
    let news = feeds.values.compactMap(\.news).first
    let chosen = WorkChoice.from(report.items, news: news)
    let hidden = report.items.count - chosen.count + report.omitted
    let rest = hidden > 0 ? [text("%@ more not shown", String(hidden))] : []
    card["text"] = (ages(feeds, now: now) + rest).joined(separator: " · ")
    if chosen.isEmpty {
      (card["items"], card["bullets"]) = ([text("Nothing open")], true)
    } else {
      card["board"] = [
        "lanes": WorkItem.Lane.allCases.map(name),
        "entries": chosen.map {
          entry($0, since: feeds[$0.source]?.silence.map { time($0, now: now) })
        },
      ]
    }
    return ["card": card, "focus": chosen.firstIndex { $0.concerns(news) }.map { $0 + 1 } ?? 0]
  }

  /// Names every service without current data. The oldest answer counts for the others.
  private func ages(_ feeds: [WorkSource: WorkFeed], now: Date) -> [String] {
    let silent = WorkSource.allCases.filter { feeds[$0]?.isStale == true }.map { source in
      let taken = feeds[source]?.last.map { " (\(text("As of %@", time($0.taken, now: now))))" }
      return text("No current data from %@", source.rawValue) + (taken ?? "")
    }
    let oldest = feeds.values.filter { !$0.isStale }.compactMap(\.last?.taken).min()
    return silent + (oldest.map { [text("As of %@", time($0, now: now))] } ?? [])
  }

  /// Old news has its time and no colour, so that nobody takes it for the current state.
  private func entry(_ item: WorkItem, since silence: String?) -> Message {
    var entry: Message = ["text": Self.short(item), "lane": name(item.lane)]
    let words = [item.pulls.first, item.remark.map(note) ?? item.status].compactMap(\.self)
    let end = silence.map { words.isEmpty ? $0 : " · " + $0 } ?? ""
    let note = Self.short(words.joined(separator: " "), Self.noteLimit - end.count) + end
    entry["note"] = note.isEmpty ? nil : note
    entry["rating"] = silence == nil ? rating(item) : nil
    return entry
  }

  /// The number and the words that tell the tasks apart, without a prefix such as fix(ldap).
  private static func short(_ item: WorkItem) -> String {
    let title = item.title.trimmingPrefix(/[a-z]+(\([^)]*\))?!?: +(?=\S)/)
    return short("\(item.id) \(title)".trimmingCharacters(in: .whitespaces), textLimit)
  }

  private static func short(_ text: String, _ limit: Int) -> String {
    text.count > limit ? text.prefix(limit - 1) + "…" : text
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
