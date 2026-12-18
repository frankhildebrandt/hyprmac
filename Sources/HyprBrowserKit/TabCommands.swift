import Foundation
import HyprBrowserControl

extension BrowserController {
  func navigate(to address: String, in id: UUID) throws -> BrowserResult {
    let window = try session.window(id)
    guard let tab = window.selection else { return try openTab(address, in: id) }
    let current = try window.visibleTab(tab)
    guard current.isWeb else { return try openTab(address, in: id) }
    if let pin = current.pin, let url = URL(string: try BrowserAddress.resolve(address)),
      !pin.allows(url, from: URL(string: current.address))
    {
      return try openTab(address, in: id, workspace: pin.workspace)
    }
    try store.update { try $0.pageChanged(tab, in: id, address: address, title: "") }
    return BrowserResult(["tab": tab.uuidString], effect: .navigate(id, tab))
  }

  /// Follow links in the originating profile without exposing the URL to another group.
  package func openLink(_ address: String, from tab: UUID, in id: UUID, workspace: UUID) throws {
    let window = try session.window(id)
    guard window.isOpen, window.selection == tab,
      (try window.visibleTab(tab).pin?.workspace ?? window.workspace) == workspace
    else { return }
    _ = try openTab(address, in: id, workspace: workspace)
    expireCloseRequests()
  }

  func openTab(_ address: String?, in window: UUID, workspace: UUID? = nil) throws -> BrowserResult
  {
    let tab = try store.update { session in
      if let workspace { try session.switchWorkspace(workspace.uuidString, in: window) }
      return try session.open(address ?? "about:blank", in: window)
    }
    let effect: BrowserEffect = address == nil ? .native(window, .address) : .none
    return BrowserResult(["tab": tab.uuidString], effect: effect)
  }

  func changeTab(_ command: BrowserCommand, target: String?, in id: UUID) throws -> BrowserResult {
    let window = try session.window(id)
    let tab: UUID
    if let target {
      tab = try window.tabID(target)
    } else {
      tab = try window.neighbor(step: command == .next ? 1 : -1)
    }
    try store.update { try $0.select(tab, in: id) }
    return BrowserResult(["tab": tab.uuidString])
  }
}
