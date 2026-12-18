import Foundation
import HyprIPC

private struct WindowRecord: Codable, Equatable {
  struct Group: Codable, Equatable {
    let order: [UUID]
    let selection: UUID?
    let sharedSelection: UUID?
  }

  let id: UUID
  let name: String?
  let isOpen: Bool
  let workspace: UUID
  let preferredMode: BrowserMode?
  let groups: [UUID: Group]

  init(_ window: BrowserWindow) {
    id = window.id
    name = window.name
    isOpen = window.isOpen
    workspace = window.workspace
    preferredMode = window.preferredMode
    groups = window.groups.mapValues {
      Group(order: $0.tabs.map(\.id), selection: $0.selection, sharedSelection: $0.sharedSelection)
    }
  }
}

extension SQLiteRecords {
  func loadWindow(_ id: UUID) throws -> BrowserWindow {
    guard let record = try read(id.uuidString, as: WindowRecord.self), record.id == id else {
      throw CommandError("Missing or inconsistent window record")
    }
    let groups = try record.groups.mapValues { group in
      let tabs = try group.order.map { id in
        guard let tab = try read(id.uuidString, as: BrowserTab.self), tab.id == id else {
          throw CommandError("Missing or inconsistent tab record")
        }
        return tab
      }
      return TabGroup(
        tabs: tabs, selection: group.selection, sharedSelection: group.sharedSelection)
    }
    return BrowserWindow(
      id: id, name: record.name, isOpen: record.isOpen, workspace: record.workspace,
      preferredMode: record.preferredMode, groups: groups)
  }

  func saveWindow(_ window: BrowserWindow?, replacing previous: BrowserWindow?) throws {
    let oldTabs = previous?.groups.values.flatMap(\.tabs) ?? []
    var remaining = Dictionary(uniqueKeysWithValues: oldTabs.map { ($0.id, $0) })
    if let window {
      let record = WindowRecord(window)
      if previous.map(WindowRecord.init) != record { try write(window.id.uuidString, record) }
      for group in window.groups.values {
        for tab in group.tabs {
          let old = remaining.removeValue(forKey: tab.id)
          if case .t3 = tab.content, old == nil { try requireNativeSupport() }
          if tab.pin != nil, old?.pin == nil { try requirePinSupport() }
          if old != tab { try write(tab.id.uuidString, tab) }
        }
      }
    } else if let previous {
      try remove(previous.id.uuidString)
    }
    for id in remaining.keys { try remove(id.uuidString) }
  }
}
