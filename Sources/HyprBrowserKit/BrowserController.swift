import Foundation
import HyprBrowserControl
import HyprIPC

package enum BrowserEffect: Equatable, Sendable {
  case none
  case focus(UUID)
  case toggle(UUID)
  case navigate(UUID, UUID)
  case native(UUID, BrowserCommand)
  case reloadConfig
  case quit
}

package struct BrowserResult {
  package let message: Message
  package let effect: BrowserEffect

  init(_ message: Message = ["accepted": true], effect: BrowserEffect = .none) {
    self.message = message
    self.effect = effect
  }
}

package final class BrowserController {
  let store: BrowserStore
  package internal(set) var settings = BrowserSettings()
  package var session: BrowserSession { store.session }

  package init(store: BrowserStore) { self.store = store }

  @discardableResult
  package func execute(_ args: [String], current: UUID? = nil) throws -> BrowserResult {
    let command = try BrowserCommand.parse(args)
    switch command {
    case .reloadConfig: return BrowserResult(effect: .reloadConfig)
    case .quit: return BrowserResult(effect: .quit)
    case .back, .forward, .reload, .stop, .address:
      return try BrowserResult(effect: .native(resolve(args[1], current: current), command))
    case .navigate:
      let id = try resolve(args[1], current: current)
      let tab = try store.update { session in
        if let tab = try session.window(id).selection {
          try session.pageChanged(tab, in: id, address: args[2], title: "")
          return tab
        }
        return try session.open(args[2], in: id)
      }
      return BrowserResult(["tab": tab.uuidString], effect: .navigate(id, tab))
    case .status: return BrowserResult(session.status(current: current))
    case .createWorkspace:
      let id = try store.update { try $0.createWorkspace(args[1]) }
      return BrowserResult(["workspace": id.uuidString])
    case .switchWorkspace:
      let id = try resolve(args[1], current: current)
      try store.update { try $0.switchWorkspace(args[2], in: id) }
      return BrowserResult(["workspace": try session.window(id).workspace.uuidString])
    case .listTabs:
      let window = try session.window(resolve(args[1], current: current))
      return BrowserResult(try window.listTabs(args[2]))
    case .open, .newTab:
      let window = try resolve(args[1], current: current)
      let address = command == .open ? args[2] : "about:blank"
      let tab = try store.update { try $0.open(address, in: window) }
      return BrowserResult(["tab": tab.uuidString])
    case .closeTab, .select, .next, .previous:
      let id = try resolve(args[1], current: current)
      let window = try session.window(id)
      let tab: UUID
      if command == .next || command == .previous {
        tab = try window.neighbor(step: command == .next ? 1 : -1)
      } else {
        tab = try window.tabID(args[2])
      }
      try store.update {
        if command == .closeTab {
          try $0.closeTab(tab, in: id)
        } else {
          try $0.select(tab, in: id)
        }
      }
      return BrowserResult(["tab": tab.uuidString])
    case .newWindow:
      let id = try store.update { $0.newWindow() }
      return BrowserResult(["window": id.uuidString], effect: .focus(id))
    case .closeWindow, .rename:
      let id = try resolve(args[1], current: current)
      try store.update {
        if command == .closeWindow { try $0.close(id) } else { try $0.rename(id, to: args[2]) }
      }
      return BrowserResult(["window": id.uuidString])
    case .activate, .toggle:
      let target = try target(args[1], current: current)
      if command == .toggle, let i = session.matchingWindow(target), session.windows[i].isOpen {
        let id = session.windows[i].id
        return BrowserResult(["window": id.uuidString], effect: .toggle(id))
      }
      let id = try store.update { try $0.activate(target, settings: settings) }
      return BrowserResult(["window": id.uuidString], effect: .focus(id))
    }
  }
}

extension BrowserController {
  private func target(_ value: String, current: UUID?) throws -> String {
    guard value == "current" else { return value }
    guard let current, try session.window(current).isOpen else {
      throw CommandError("No current browser window")
    }
    return current.uuidString
  }

  func resolve(_ value: String, current: UUID?) throws -> UUID {
    let name = try target(value, current: current)
    guard let index = session.matchingWindow(name), session.windows[index].isOpen else {
      throw CommandError("Unknown or closed browser window")
    }
    return session.windows[index].id
  }
}
