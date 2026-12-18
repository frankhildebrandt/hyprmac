import Foundation
import HyprBrowserControl
import HyprIPC

extension BrowserTab {
  /// Moving a live pin to another site requires an explicit unload first.
  package func acceptsPinStart(_ start: String) -> Bool {
    guard isWeb, var pin, let url = URL(string: start), let current = URL(string: address) else {
      return false
    }
    if pin.isUnloaded { return true }
    guard pin.allows(url) else { return false }
    pin.start = start
    return pin.allows(current)
  }
}

extension BrowserPin {
  package func allows(_ url: URL, from current: URL? = nil) -> Bool {
    guard let home = URL(string: start), let host = home.host,
      url.host?.lowercased() == host.lowercased(),
      let source = home.scheme?.lowercased(), let target = url.scheme?.lowercased()
    else { return false }
    if current?.scheme?.lowercased() == "https", target == "http" { return false }
    let startPort = home.port ?? (source == "https" ? 443 : 80)
    let targetPort = url.port ?? (target == "https" ? 443 : 80)
    if source == target { return startPort == targetPort }
    return source == "http" && startPort == 80 && target == "https" && targetPort == 443
  }
}

extension BrowserSession {
  package mutating func pin(_ id: UUID, in window: UUID, scope: PinScope) throws {
    let i = try index(of: window)
    let tab = try windows[i].visibleTab(id)
    guard tab.address != "about:blank" else { throw CommandError("A pin needs an HTTP(S) URL") }
    var pin =
      tab.pin
      ?? BrowserPin(
        workspace: windows[i].workspace, scope: scope, start: tab.isWeb ? tab.address : "")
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
  package func pin(for id: UUID, ownedBy profile: UUID) -> BrowserPin? {
    groups[profile]?.tabs.first { $0.id == id }?.pin
  }

  mutating func setPin(_ pin: BrowserPin?, on tab: BrowserTab) throws {
    let owner = tab.pin?.workspace ?? workspace
    guard let index = groups[owner]?.tabs.firstIndex(where: { $0.id == tab.id }) else {
      throw CommandError("Unknown tab")
    }
    groups[owner]?.tabs[index].pin = pin
    if let pin, pin.isUnloaded, case .web = tab.content {
      groups[owner]?.tabs[index].content = .web(address: pin.start, title: "")
    }
    if pin == nil, groups[owner]?.selection == nil { groups[owner]?.selection = tab.id }
    if pin?.scope != .window { clearSharedSelection(tab.id) }
  }

  mutating func clearSharedSelection(_ id: UUID) {
    for profile in groups.keys where groups[profile]?.sharedSelection == id {
      groups[profile]?.sharedSelection = nil
    }
  }
}
