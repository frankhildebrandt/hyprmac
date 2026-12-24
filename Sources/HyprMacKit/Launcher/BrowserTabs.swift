/// Tabs of the running HyprBrowser. Their titles stay in memory only while the search is open.
struct BrowserTabs {
  let window: String?
  let entries: [LauncherEntry]

  /// Selected tabs are left out because their windows are already in the search.
  nonisolated(nonsending) static func read(_ call: ([String]) async throws -> Object) async throws
    -> BrowserTabs
  {
    let windows = (try await call(["browser.status"])["windows"] as? [Object] ?? [])
      .filter { $0["open"] as? Bool == true }
    let current = windows.first { $0["current"] as? Bool == true } ?? windows.first
    var entries: [LauncherEntry] = []
    for window in windows { entries += try await tabs(of: window, call) }
    return BrowserTabs(window: current?["id"] as? String, entries: entries)
  }

  nonisolated(nonsending) private static func tabs(
    of window: Object, _ call: ([String]) async throws -> Object
  ) async throws -> [LauncherEntry] {
    guard let id = window["id"] as? String else { return [] }
    var rows: [Object] = []
    var offset: Int? = 0
    while let start = offset, rows.count < 200 {
      let page = try await call(["browser.tab.list", id, String(start)])
      rows += page["tabs"] as? [Object] ?? []
      offset = page["next"] as? Int
    }
    return rows.compactMap { row in
      guard let tab = row["id"] as? String, let address = row["address"] as? String,
        row["selected"] as? Bool != true
      else { return nil }
      let title = row["title"] as? String ?? ""
      return LauncherEntry(
        kind: .tab, title: title.isEmpty ? address : title, subtitle: address,
        detail: window["name"] as? String ?? "",
        steps: [["browser.tab.select", id, tab], ["browser.window.activate", id]])
    }
  }
}
