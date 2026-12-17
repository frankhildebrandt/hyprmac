import Foundation
import HyprIPC

extension BrowserSession {
  @discardableResult
  package mutating func open(_ address: String, in window: UUID) throws -> UUID {
    let index = try index(of: window)
    let tab = try BrowserTab(address: BrowserAddress.resolve(address))
    let workspace = windows[index].workspace
    windows[index].groups[workspace, default: TabGroup()].tabs.append(tab)
    windows[index].groups[workspace]?.selection = tab.id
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
    guard windows[i].tabs.contains(where: { $0.id == id }) else {
      throw CommandError("Unknown tab")
    }
    windows[i].groups[workspace]?.selection = id
  }

  package mutating func closeTab(_ id: UUID, in window: UUID) throws {
    let i = try index(of: window)
    let workspace = windows[i].workspace
    guard let tab = windows[i].tabs.firstIndex(where: { $0.id == id }) else {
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
