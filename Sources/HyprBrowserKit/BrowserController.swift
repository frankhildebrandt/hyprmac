import Foundation
import HyprBrowserControl
import HyprIPC
import HyprT3

package enum BrowserEffect: Equatable, Sendable {
  case none
  case focus(UUID)
  case toggle(UUID)
  case navigate(UUID, UUID)
  case edit(UUID, String)
  case native(UUID, BrowserCommand)
  case t3(UUID, BrowserCommand)
  case location(UUID, LocationTarget?)
  case closePrompt(UUID, CloseRequest?)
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
  let canPin: (BrowserTab) -> Bool
  var pendingClosures: [UUID: CloseRequest] = [:]
  package internal(set) var settings = BrowserSettings()
  package var session: BrowserSession { store.session }

  package init(store: BrowserStore, canPin: @escaping (BrowserTab) -> Bool = { _ in true }) {
    self.store = store
    self.canPin = canPin
  }

  package func recordPage(_ tab: UUID, in window: UUID, address: String, title: String) throws {
    try store.update { try $0.pageChanged(tab, in: window, address: address, title: title) }
  }

  @discardableResult
  package func execute(
    _ args: [String], current: UUID? = nil, desktop: T3Desktop? = nil,
    searchResult: (UUID, UUID) -> T3WebThread? = { _, _ in nil }
  ) throws -> BrowserResult {
    let command = try BrowserCommand.parse(args)
    defer { expireCloseRequests() }
    switch command {
    case .reloadConfig: return BrowserResult(effect: .reloadConfig)
    case .quit: return BrowserResult(effect: .quit)
    case .showLocation, .cancelLocation:
      let id = try resolve(args[1], current: current)
      let target = command == .showLocation ? LocationTarget(rawValue: args[2]) : nil
      return BrowserResult(effect: .location(id, target))
    case .openWebT3:
      let id = try resolve(args[1], current: current)
      guard let desktop else { throw T3DesktopUnavailable() }
      let profile = try session.window(id).workspace
      let match = UUID(uuidString: args[3]).flatMap { searchResult(profile, $0) }
      guard
        let thread = match ?? T3WebThread(link: args[3])
          ?? T3WebThread(localLink: args[3], on: desktop)
      else {
        throw CommandError("Invalid T3 link or expired search result")
      }
      return try openWebThread(thread, on: desktop, in: id, new: args[2] == "new")
    case .searchT3, .connectT3, .disconnectT3, .statusT3, .lookupT3, .reviewedT3,
      .receiptT3, .earlierT3,
      .launchT3, .projectsT3, .threadsT3,
      .catalogT3, .chooseT3, .sendT3, .refreshT3:
      return try BrowserResult(effect: .t3(resolve(args[1], current: current), command))
    case .originT3:
      let id = try resolve(args[1], current: current)
      let window = try session.window(id)
      guard let tab = window.selectedTab,
        !tab.isWeb, let pin = tab.pin
      else { throw CommandError("Expected a T3 pin") }
      try store.update { session in
        try session.switchWorkspace(pin.workspace.uuidString, in: id)
        try session.select(tab.id, in: id)
      }
      return BrowserResult(effect: .focus(id))
    case .openT3:
      return try openThread(
        args[3], in: resolve(args[1], current: current), dedicated: args[2] == "window")
    case .openLocation:
      let id = try resolve(args[1], current: current)
      let input = args[3].trimmingCharacters(in: .whitespacesAndNewlines)
      if input.hasPrefix("https://"), let thread = T3WebThread(link: input) {
        guard let desktop else { throw T3DesktopUnavailable() }
        return try openWebThread(thread, on: desktop, in: id, new: args[2] == "new")
      }
      if let desktop, let address = SearchEngine.localThreadInput(input, on: desktop) {
        if args[2] == LocationTarget.current.rawValue, let tab = try session.window(id).selectedTab,
          tab.address == input, tab.webThread(on: desktop) != nil
        {
          return BrowserResult(["tab": tab.id.uuidString])
        }
        guard let thread = T3WebThread(localLink: address, on: desktop) else {
          throw InvalidLocalT3Link()
        }
        return try openWebThread(thread, on: desktop, in: id, new: args[2] == "new")
      }
      if BrowserAddress.containsThreadLink(input) {
        return try openThread(input, in: id, dedicated: false)
      }
      let address = try settings.searchEngine.resolve(args[3])
      return try args[2] == LocationTarget.new.rawValue
        ? openTab(address, in: id) : navigate(to: address, in: id)
    case .edit:
      let id = try resolve(args[1], current: current)
      guard current == id else { throw CommandError("Editing requires the active browser window") }
      return BrowserResult(effect: .edit(id, args[2]))
    case .back, .forward, .reload, .stop, .address:
      return try BrowserResult(effect: .native(resolve(args[1], current: current), command))
    case .navigate:
      return try navigate(to: args[2], in: resolve(args[1], current: current))
    case .status: return BrowserResult(session.status(current: current, settings: settings))
    case .createWorkspace:
      let id = try store.update { try $0.createWorkspace(args[1]) }
      return BrowserResult(["workspace": id.uuidString])
    case .switchWorkspace:
      let id = try resolve(args[1], current: current)
      try store.update { try $0.switchWorkspace(args[2], in: id) }
      return BrowserResult(["workspace": try session.window(id).workspace.uuidString])
    case .listTabs, .search:
      let window = try session.window(resolve(args[1], current: current))
      let query = command == .search ? args[2] : ""
      return BrowserResult(try window.listTabs(args[command == .search ? 3 : 2], matching: query))
    case .open, .newTab:
      return try openTab(command == .open ? args[2] : nil, in: resolve(args[1], current: current))
    case .pin, .unpin, .configurePin, .openPinStart:
      return try pinCommand(command, args, in: resolve(args[1], current: current))
    case .closeTab, .closeWindow:
      let id = try resolve(args[1], current: current)
      return try close(session.window(id), tab: command == .closeTab ? args[2] : nil)
    case .resolveClose:
      return try resolveClose(request: args[1], discard: args[2] == "discard")
    case .select, .next, .previous:
      return try changeTab(
        command, target: args.dropFirst(2).first, in: resolve(args[1], current: current))
    case .viewMode:
      let id = try resolve(args[1], current: current)
      try store.update { session in
        let index = try session.index(of: id)
        session.windows[index].preferredMode = BrowserMode(rawValue: args[2])
      }
      return BrowserResult(["window": id.uuidString, "view": args[2]])
    case .openLink:
      return try openExternalLink(args[2], target: args[1], current: current, desktop: desktop)
    case .newWindow:
      let id = try store.update { $0.newWindow() }
      return BrowserResult(["window": id.uuidString], effect: .focus(id))
    case .rename:
      let id = try resolve(args[1], current: current)
      try store.update { try $0.rename(id, to: args[2]) }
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

  package func resolve(_ value: String, current: UUID?) throws -> UUID {
    let name = try target(value, current: current)
    guard let index = session.matchingWindow(name), session.windows[index].isOpen else {
      throw CommandError("Unknown or closed browser window")
    }
    return session.windows[index].id
  }
}
