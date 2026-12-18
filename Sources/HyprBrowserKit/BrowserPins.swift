import Foundation
import HyprBrowserControl
import HyprIPC

extension BrowserSession {
  package mutating func pin(_ id: UUID, in window: UUID, scope: PinScope) throws {
    let i = try index(of: window)
    let tab = try windows[i].visibleTab(id)
    guard tab.address != "about:blank" else { throw CommandError("A pin needs an HTTP(S) URL") }
    var pin =
      tab.pin ?? BrowserPin(workspace: windows[i].workspace, scope: scope, start: tab.address)
    pin.scope = scope
    try windows[i].setPin(pin, on: tab)
  }

  package mutating func unpin(_ id: UUID, in window: UUID) throws {
    let i = try index(of: window)
    let tab = try windows[i].visibleTab(id)
    try windows[i].setPin(nil, on: tab)
  }
}

extension BrowserWindow {
  mutating func setPin(_ pin: BrowserPin?, on tab: BrowserTab) throws {
    let owner = tab.pin?.workspace ?? workspace
    guard let index = groups[owner]?.tabs.firstIndex(where: { $0.id == tab.id }) else {
      throw CommandError("Unknown tab")
    }
    groups[owner]?.tabs[index].pin = pin
    if pin == nil, groups[owner]?.selection == nil { groups[owner]?.selection = tab.id }
    if pin?.scope != .window { clearSharedSelection(tab.id) }
  }

  mutating func clearSharedSelection(_ id: UUID) {
    for profile in groups.keys where groups[profile]?.sharedSelection == id {
      groups[profile]?.sharedSelection = nil
    }
  }
}
