import Foundation
import HyprBrowserControl
import HyprIPC
import HyprT3

package struct T3DesktopUnavailable: LocalizedError {
  package init() {}
  package var errorDescription: String? { "Local T3 desktop unavailable. Start T3 Code and retry." }
}

package struct InvalidLocalT3Link: LocalizedError {
  package var errorDescription: String? { "Invalid local T3 thread link" }
}

extension BrowserController {
  func openWebThread(_ thread: T3WebThread, on desktop: T3Desktop, in id: UUID, new: Bool) throws
    -> BrowserResult
  {
    guard let address = thread.address(on: desktop) else {
      throw CommandError("Invalid thread for the local T3 environment")
    }
    let window = try session.window(id)
    if let match = window.groups[window.workspace]?.tabs.first(where: {
      $0.webThread(on: desktop) == thread
    }) {
      return try changeTab(.select, target: match.id.uuidString, in: id)
    }
    if new || window.selectedTab?.pin != nil { return try openTab(address, in: id) }
    return try navigate(to: address, in: id)
  }

  func openThread(_ input: String, in source: UUID, dedicated: Bool) throws -> BrowserResult {
    let link = try ThreadLink.parse(input)
    let id = T3ThreadID(environmentID: link.environment, threadID: link.thread)
    return try openThread(id, in: source, dedicated: dedicated)
  }

  /// A dedicated view remains identifiable even if its window is renamed or changes profiles.
  package func openThread(_ id: T3ThreadID, in source: UUID, dedicated: Bool, endpoint: URL? = nil)
    throws -> BrowserResult
  {
    let candidate = BrowserTab(
      content: .t3(id), dedicated: dedicated, endpoint: id.environmentID == nil ? endpoint : nil)
    try candidate.validateThread()
    let profile = try session.window(source).workspace
    defer { expireCloseRequests() }
    return try store.update { session in
      for window in session.windows where dedicated || window.id == source {
        if !window.isOpen, settings.options(for: window)?.restore == false { continue }
        guard
          let tab = window.groups[profile]?.tabs.first(where: {
            $0.content == candidate.content && $0.endpoint == candidate.endpoint
              && (!dedicated || $0.dedicated)
          })
        else { continue }
        try session.activate(window.id.uuidString)
        try session.switchWorkspace(profile.uuidString, in: window.id)
        try session.select(tab.id, in: window.id)
        return focused(tab.id, in: window.id)
      }
      let window = dedicated ? session.newWindow() : source
      if dedicated { try session.switchWorkspace(profile.uuidString, in: window) }
      return try focused(session.append(candidate, in: window), in: window)
    }
  }

  private func focused(_ tab: UUID, in window: UUID) -> BrowserResult {
    BrowserResult(["window": window.uuidString, "tab": tab.uuidString], effect: .focus(window))
  }
}

extension BrowserTab {
  /// A panel or anchor on an existing page is not part of its thread identity.
  func webThread(on desktop: T3Desktop) -> T3WebThread? {
    guard isWeb else { return nil }
    var route = address.prefix { $0 != "?" && $0 != "#" }
    if route.last == "/" { route.removeLast() }
    return T3WebThread(localLink: String(route), on: desktop)
  }

  func validateThread() throws {
    guard case .t3(let id) = content else { return }
    if id.environmentID != nil {
      guard endpoint == nil else { throw CommandError("Unexpected local endpoint") }
      _ = try ThreadLink.parse(address)
    } else {
      guard let endpoint, endpoint.host != nil, endpoint.user == nil, endpoint.password == nil,
        endpoint.query == nil, endpoint.fragment == nil, endpoint.path == "/mcp",
        !id.threadID.isEmpty, id.threadID.utf8.count <= 16_384,
        id.threadID.rangeOfCharacter(from: .controlCharacters) == nil
      else { throw CommandError("Invalid local thread reference") }
    }
  }
}
