import Foundation
import HyprBrowserControl
import HyprIPC

extension BrowserSession {
  @discardableResult
  package mutating func open(_ address: String, in window: UUID) throws -> UUID {
    try append(
      BrowserTab(content: .web(address: BrowserAddress.resolve(address), title: "")), in: window)
  }

  mutating func append(_ tab: BrowserTab, in window: UUID) throws -> UUID {
    let index = try index(of: window)
    let workspace = windows[index].workspace
    windows[index].groups[workspace, default: TabGroup()].tabs.append(tab)
    windows[index].groups[workspace]?.selection = tab.id
    windows[index].groups[workspace]?.sharedSelection = nil
    return tab.id
  }

  package mutating func pageChanged(
    _ id: UUID, in window: UUID, address: String, title: String
  ) throws {
    let i = try index(of: window)
    for (profile, group) in windows[i].groups {
      guard let tab = group.tabs.firstIndex(where: { $0.id == id }) else { continue }
      guard case .web = group.tabs[tab].content else { return }
      let address = try BrowserAddress.resolve(address)
      if let pin = group.tabs[tab].pin {
        guard !pin.isUnloaded, let url = URL(string: address),
          pin.allows(url, from: URL(string: group.tabs[tab].address))
        else { return }
      }
      windows[i].groups[profile]?.tabs[tab].content = .web(address: address, title: title)
      return
    }
  }

  package mutating func select(_ id: UUID, in window: UUID) throws {
    let i = try index(of: window)
    let workspace = windows[i].workspace
    let tab = try windows[i].visibleTab(id)
    if var pin = tab.pin, pin.isUnloaded {
      pin.isUnloaded = false
      try windows[i].setPin(pin, on: tab)
    }
    if !tab.isWeb, let pin = tab.pin { windows[i].workspace = pin.workspace }
    let selectedProfile = windows[i].workspace
    if let pin = tab.pin, pin.workspace != selectedProfile {
      windows[i].groups[workspace, default: TabGroup()].sharedSelection = id
    } else {
      windows[i].groups[selectedProfile]?.selection = id
      windows[i].groups[selectedProfile]?.sharedSelection = nil
    }
  }

  package mutating func closeTab(_ id: UUID, in window: UUID) throws {
    let i = try index(of: window)
    let tab = try windows[i].visibleTab(id)
    let owner = tab.pin?.workspace ?? windows[i].workspace
    guard let index = windows[i].groups[owner]?.tabs.firstIndex(where: { $0.id == id }) else {
      throw CommandError("Unknown tab")
    }
    windows[i].groups[owner]?.close(at: index)
    windows[i].clearSharedSelection(id)
  }
}

extension TabGroup {
  mutating func close(at index: Int) {
    let tab = tabs[index]
    if selection == tab.id { selection = replacement(for: tab.id) }
    if let pin = tab.pin {
      if case .web = tab.content { tabs[index].content = .web(address: pin.start, title: "") }
      tabs[index].pin?.isUnloaded = true
    } else {
      tabs.remove(at: index)
    }
  }

  /// Follow the displayed order without waking a pin or opening another profile's page.
  private func replacement(for id: UUID) -> UUID? {
    let order = tabs.filter { $0.pin?.scope == .window } + localTabs
    guard let index = order.firstIndex(where: { $0.id == id }) else { return nil }
    return order.dropFirst(index + 1).first { $0.pin?.isUnloaded != true }?.id
      ?? order.prefix(index).last { $0.pin?.isUnloaded != true }?.id
  }
}

extension BrowserWindow {
  func visibleTab(_ id: UUID) throws -> BrowserTab {
    guard let tab = tabs.first(where: { $0.id == id }) else { throw CommandError("Unknown tab") }
    return tab
  }

  func neighbor(step: Int) throws -> UUID {
    let tabs = self.tabs
    guard let index = tabs.firstIndex(where: { $0.id == selection }) else {
      if let tab = step > 0 ? tabs.first : tabs.last { return tab.id }
      throw CommandError("No current tab")
    }
    return tabs[(index + step + tabs.count) % tabs.count].id
  }

  func tabID(_ target: String) throws -> UUID {
    guard let id = target == "current" ? selection : UUID(uuidString: target) else {
      throw CommandError("Expected a tab UUID or current")
    }
    return id
  }
}
