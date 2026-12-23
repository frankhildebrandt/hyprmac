import Foundation
import Observation

/// The state of the open search. Entries may arrive while the user is typing.
@MainActor @Observable final class LauncherSearch {
  private static let limit = 40

  private(set) var matches: [LauncherEntry] = []
  private var chosen: LauncherEntry.ID?

  var entries: [LauncherEntry] = [] { didSet { update() } }
  /// An open browser window that can take a web search.
  var browserWindow: String? { didSet { update() } }
  var query = "" {
    didSet {
      guard query != oldValue else { return }
      chosen = nil
      update()
    }
  }

  var selected: LauncherEntry? { matches.first { $0.id == chosen } ?? matches.first }
  var selection: LauncherEntry.ID? { selected?.id }

  func move(by step: Int) {
    guard let selection, let index = matches.firstIndex(where: { $0.id == selection }) else {
      return
    }
    chosen = matches[(index + step + matches.count) % matches.count].id
  }

  func replace(_ kind: LauncherEntry.Kind, with rows: [LauncherEntry]) {
    entries = entries.filter { $0.kind != kind } + rows
  }

  private func update() {
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else {
      matches = ranked { $0.kind == .window || $0.kind == .action ? 0 : nil }
      return
    }
    matches = ranked { $0.rank(for: text) } + web(text)
  }

  /// Equal ranks keep the order of the entries, such as the most recent window first.
  private func ranked(_ rank: (LauncherEntry) -> Int?) -> [LauncherEntry] {
    let found = entries.enumerated().compactMap { index, entry in
      rank(entry).map { (order: ($0, entry.kind.priority, index), entry: entry) }
    }
    return found.sorted { $0.order < $1.order }.prefix(Self.limit).map(\.entry)
  }

  private func web(_ text: String) -> [LauncherEntry] {
    guard let browserWindow else { return [] }
    return [
      LauncherEntry(
        kind: .web, title: text,
        steps: [
          ["browser.location.open", browserWindow, "new", text],
          ["browser.window.activate", browserWindow],
        ])
    ]
  }
}

extension LauncherEntry {
  /// A name that starts with the query comes first, then words that do, then any part of a word.
  fileprivate func rank(for query: String) -> Int? {
    let names = [title, alias, subtitle]
    let label = names.joined(separator: " ")
    let words = query.split(whereSeparator: \.isWhitespace)
    guard words.allSatisfy({ label.finds($0) }) else { return nil }
    if names.contains(where: { $0.finds(query, atStart: true) }) { return 0 }
    let parts = label.split { !$0.isLetter && !$0.isNumber }
    return words.allSatisfy { word in parts.contains { $0.finds(word, atStart: true) } } ? 1 : 2
  }
}

extension StringProtocol {
  fileprivate func finds(_ text: some StringProtocol, atStart: Bool = false) -> Bool {
    let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
    return range(of: text, options: atStart ? options.union(.anchored) : options) != nil
  }
}
