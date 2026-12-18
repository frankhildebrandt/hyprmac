import Foundation
import HyprBrowserControl
import HyprT3

extension BrowserController {
  func openThread(_ input: String, in source: UUID, dedicated: Bool) throws -> BrowserResult {
    let link = try ThreadLink.parse(input)
    let id = T3ThreadID(environmentID: link.environment, threadID: link.thread)
    return try openThread(id, in: source, dedicated: dedicated)
  }

  /// A dedicated view remains identifiable even if its window is renamed or changes profiles.
  package func openThread(_ id: T3ThreadID, in source: UUID, dedicated: Bool) throws
    -> BrowserResult
  {
    let profile = try session.window(source).workspace
    return try store.update { session in
      let existing = session.windows.first { window in
        (dedicated || window.id == source)
          && window.groups[profile]?.tabs.contains {
            $0.content == .t3(id) && (!dedicated || $0.dedicated)
          } == true
      }
      let window = existing?.id ?? (dedicated ? session.newWindow() : source)
      if dedicated {
        try session.activate(window.uuidString)
        try session.switchWorkspace(profile.uuidString, in: window)
      }
      let tab: UUID
      if let found = existing?.groups[profile]?.tabs.first(where: {
        $0.content == .t3(id) && (!dedicated || $0.dedicated)
      }) {
        tab = found.id
        try session.select(tab, in: window)
      } else {
        tab = try session.append(BrowserTab(content: .t3(id), dedicated: dedicated), in: window)
      }
      return BrowserResult(
        ["window": window.uuidString, "tab": tab.uuidString], effect: .focus(window))
    }
  }
}
