import Foundation
import HyprBrowserControl

extension BrowserController {
  func navigate(to address: String, in id: UUID) throws -> BrowserResult {
    let tab = try store.update { session in
      if let tab = try session.window(id).selection {
        try session.pageChanged(tab, in: id, address: address, title: "")
        return tab
      }
      return try session.open(address, in: id)
    }
    return BrowserResult(["tab": tab.uuidString], effect: .navigate(id, tab))
  }

  func openTab(_ address: String?, in window: UUID) throws -> BrowserResult {
    let tab = try store.update { try $0.open(address ?? "about:blank", in: window) }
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
    try store.update {
      if command == .closeTab {
        try $0.closeTab(tab, in: id)
      } else {
        try $0.select(tab, in: id)
      }
    }
    return BrowserResult(["tab": tab.uuidString])
  }
}
