import Foundation
import HyprBrowserControl
import HyprIPC

extension BrowserSession {
  @discardableResult
  package mutating func open(_ address: String, in window: UUID) throws -> UUID {
    let index = try index(of: window)
    let tab = try BrowserTab(address: BrowserAddress.resolve(address))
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
      windows[i].groups[profile]?.tabs[tab].address = try BrowserAddress.resolve(address)
      windows[i].groups[profile]?.tabs[tab].title = title
      return
    }
  }

  package mutating func select(_ id: UUID, in window: UUID) throws {
    let i = try index(of: window)
    let workspace = windows[i].workspace
    let tab = try windows[i].visibleTab(id)
    if let pin = tab.pin, pin.workspace != workspace {
      windows[i].groups[workspace, default: TabGroup()].sharedSelection = id
    } else {
      windows[i].groups[workspace]?.selection = id
      windows[i].groups[workspace]?.sharedSelection = nil
    }
  }

  package mutating func closeTab(_ id: UUID, in window: UUID) throws {
    let i = try index(of: window)
    let workspace = windows[i].workspace
    guard let tab = windows[i].groups[workspace]?.tabs.firstIndex(where: { $0.id == id }) else {
      throw CommandError("Unknown tab")
    }
    windows[i].groups[workspace]?.remove(at: tab)
  }
}

extension TabGroup {
  mutating func remove(at index: Int) {
    let removed = tabs.remove(at: index)
    guard selection == removed.id else { return }
    selection = tabs.isEmpty ? nil : tabs[min(index, tabs.count - 1)].id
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
