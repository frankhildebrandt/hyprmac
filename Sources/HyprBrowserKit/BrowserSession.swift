import Foundation
import HyprBrowserControl
import HyprIPC

package struct BrowserSession: Equatable, Sendable {
  package internal(set) var windows: [BrowserWindow] = []
  package internal(set) var workspaces = [BrowserWorkspace(name: "default")]

  package init() {}

  @discardableResult
  package mutating func activate(_ name: String) throws -> UUID {
    if let index = matchingWindow(name) {
      windows[index].isOpen = true
      return windows[index].id
    }
    try BrowserCommand.checkName(name)
    return addWindow(name: name)
  }

  @discardableResult
  package mutating func newWindow() -> UUID {
    addWindow(name: nil)
  }

  private mutating func addWindow(name: String?) -> UUID {
    let window = BrowserWindow(name: name, workspace: workspaces[0].id)
    windows.append(window)
    return window.id
  }

  package mutating func rename(_ id: UUID, to name: String) throws {
    try BrowserCommand.checkName(name)
    guard !windows.contains(where: { $0.name == name && $0.id != id }) else {
      throw CommandError("Browser window name already in use")
    }
    windows[try index(of: id)].name = name
  }

  package mutating func close(_ id: UUID) throws {
    let i = try index(of: id)
    if windows[i].name == nil {
      windows.remove(at: i)
    } else {
      windows[i].isOpen = false
    }
  }

  package func window(_ id: UUID) throws -> BrowserWindow {
    windows[try index(of: id, includingClosed: true)]
  }

  func matchingWindow(_ target: String) -> Int? {
    let id = UUID(uuidString: target)
    return windows.firstIndex { $0.name == target || $0.id == id }
  }

  func index(of id: UUID, includingClosed: Bool = false) throws -> Int {
    guard let index = windows.firstIndex(where: { $0.id == id }) else {
      throw CommandError("Unknown browser window")
    }
    guard includingClosed || windows[index].isOpen else {
      throw CommandError("Browser window is closed")
    }
    return index
  }
}

package struct BrowserWorkspace: Codable, Equatable, Sendable {
  package internal(set) var id = UUID()
  package let name: String
}

extension BrowserSession {
  @discardableResult
  package mutating func createWorkspace(_ name: String) throws -> UUID {
    try BrowserCommand.checkName(name)
    guard !workspaces.contains(where: { $0.name == name }) else {
      throw CommandError("Browser workspace name already in use")
    }
    let workspace = BrowserWorkspace(name: name)
    workspaces.append(workspace)
    return workspace.id
  }

  package mutating func switchWorkspace(_ name: String, in window: UUID) throws {
    let id = UUID(uuidString: name)
    guard let workspace = workspaces.first(where: { $0.name == name || $0.id == id }) else {
      throw CommandError("Unknown browser workspace")
    }
    try switchWorkspace(workspace.id, in: window)
  }

  mutating func switchWorkspace(_ id: UUID, in window: UUID) throws {
    windows[try index(of: window)].workspace = id
  }
}
