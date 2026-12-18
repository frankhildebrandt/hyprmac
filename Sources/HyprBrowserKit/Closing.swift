import Foundation
import HyprIPC

package struct CloseRequest: Equatable, Sendable {
  package let id = UUID()
  package let otherTabs: Int
  package var pins: Int { pinState.count }
  private let pinState: [UUID: BrowserPin]
  private let windowID: UUID
  private let workspace: UUID
  private let tabs: Set<UUID>

  init?(_ window: BrowserWindow) {
    guard window.name == nil else { return nil }
    windowID = window.id
    tabs = Set(window.tabIDs)
    otherTabs = tabs.count - (window.groups[window.workspace]?.tabs.count ?? 0)
    pinState = window.pinState
    guard otherTabs > 0 || !pinState.isEmpty else { return nil }
    workspace = window.workspace
  }

  package func matches(_ window: BrowserWindow) -> Bool {
    window.id == windowID && window.isOpen && window.name == nil && window.workspace == workspace
      && tabs == Set(window.tabIDs) && pinState == window.pinState
  }
}

extension BrowserWindow {
  fileprivate var pinState: [UUID: BrowserPin] {
    var pins: [UUID: BrowserPin] = [:]
    for group in groups.values {
      for tab in group.tabs where tab.pin != nil { pins[tab.id] = tab.pin }
    }
    return pins
  }
}

extension BrowserController {
  func expireCloseRequests() {
    guard !pendingClosures.isEmpty else { return }
    pendingClosures = pendingClosures.filter { id, request in
      guard let window = try? session.window(id) else { return false }
      return request.matches(window)
    }
  }

  func resolveClose(request: String, discard: Bool) throws -> BrowserResult {
    guard let token = UUID(uuidString: request),
      let id = pendingClosures.first(where: { $0.value.id == token })?.key
    else { throw CommandError("Unknown or expired close request") }
    if discard { try store.update { try $0.close(id) } }
    pendingClosures[id] = nil
    return BrowserResult(
      ["window": id.uuidString, "closed": discard], effect: .closePrompt(id, nil))
  }

  func close(_ window: BrowserWindow, tab target: String?) throws -> BrowserResult {
    let visible = window.tabs
    let tab: BrowserTab?
    if let target, target != "current" || !visible.isEmpty {
      if target == "current", window.selection == nil {
        return BrowserResult(["window": window.id.uuidString])
      }
      let id = try window.tabID(target)
      tab = visible.first { $0.id == id }
      guard tab != nil else { throw CommandError("Unknown tab") }
    } else {
      tab = nil
    }
    let closeWindow = tab == nil || (visible.count == 1 && tab?.pin == nil)
    if closeWindow, let request = pendingClosures[window.id] ?? CloseRequest(window) {
      pendingClosures[window.id] = request
      return BrowserResult(
        [
          "confirmationRequired": true, "request": request.id.uuidString,
          "window": window.id.uuidString, "otherTabs": request.otherTabs, "pins": request.pins,
        ], effect: .closePrompt(window.id, request))
    }
    try store.update {
      if let tab { try $0.closeTab(tab.id, in: window.id) }
      if closeWindow { try $0.close(window.id) }
    }
    var result: Message = ["window": window.id.uuidString]
    result["tab"] = tab?.id.uuidString
    return BrowserResult(result)
  }
}
