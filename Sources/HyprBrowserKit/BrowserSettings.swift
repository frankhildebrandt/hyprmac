import Foundation
import HyprBrowserControl
import HyprConfig
import HyprIPC

package typealias BrowserMode = HyprBrowserControl.BrowserMode

package struct WindowOptions: Equatable, Sendable {
  package let name: String
  package let workspace: String
  package let mode: BrowserMode
  package let autostart: Bool
  package let restore: Bool
}

package struct BrowserSettings: Equatable, Sendable {
  package private(set) var language: AppLanguage?
  package private(set) var mode: BrowserMode = .vertical
  package private(set) var sidebarWidth = 232
  package private(set) var searchEngine = SearchEngine()
  package private(set) var workspaces: [String] = []
  package private(set) var windows: [WindowOptions] = []

  private var shortcuts = AppShortcuts()
  package var localBindings: [String: [String]] { shortcuts.local }
  package var globalBindings: [String: [String]] { shortcuts.global }

  package init() {}

  func options(for window: BrowserWindow) -> WindowOptions? {
    windows.first { $0.name == window.name }
  }

  package func mode(for window: BrowserWindow) -> BrowserMode {
    window.preferredMode ?? options(for: window)?.mode ?? mode
  }

  package static func read(_ url: URL) throws -> Self {
    var result = Self()
    guard FileManager.default.fileExists(atPath: url.path) else { return result }
    let rows = try LuaReader.declarations(in: url, program: declarations)
    for row in rows where row.fields.first == "option" {
      try row.check { try result.applyOption($0) }
    }
    for row in rows where row.fields.first != "option" { try row.check { try result.add($0) } }
    for row in rows where row.fields.first == "window" {
      try row.check(result.checkWorkspace(ofWindow:))
    }
    return result
  }

  private mutating func add(_ fields: [String]) throws {
    switch (fields.first, fields.count) {
    case ("bind", 4...):
      try shortcuts.bind(fields) { _ = try BrowserCommand.validatedAction($0) }
    case ("workspace", 2):
      try BrowserCommand.checkName(fields[1])
      guard !workspaces.contains(fields[1]) else {
        throw CommandError("Duplicate browser workspace")
      }
      workspaces.append(fields[1])
    case ("window", 6):
      try BrowserCommand.checkName(fields[1])
      guard !windows.contains(where: { $0.name == fields[1] }) else {
        throw CommandError("Duplicate browser window")
      }
      let value = fields[3].isEmpty ? mode.rawValue : fields[3]
      guard let mode = BrowserMode(rawValue: value), let autostart = Bool(fields[4]),
        let restore = Bool(fields[5])
      else { throw CommandError("Invalid browser window options") }
      windows.append(
        WindowOptions(
          name: fields[1], workspace: fields[2], mode: mode, autostart: autostart,
          restore: restore))
    default: throw CommandError("Invalid browser declaration")
    }
  }

  /// A window may name a workspace that is declared further down in the file.
  private func checkWorkspace(ofWindow fields: [String]) throws {
    guard fields[2] == "default" || workspaces.contains(fields[2]) else {
      throw CommandError("Undefined browser workspace")
    }
  }

  private mutating func applyOption(_ fields: [String]) throws {
    guard fields.count == 3 else { throw CommandError("Expected option and value") }
    if fields[1] == "language" {
      language = try AppLanguage(fields[2])
    } else if fields[1] == "mode", let value = BrowserMode(rawValue: fields[2]) {
      mode = value
    } else if fields[1] == "search_engine" {
      searchEngine = try SearchEngine(template: fields[2])
    } else if fields[1] == "sidebar_width", let width = Int(fields[2]), (160...480).contains(width)
    {
      sidebarWidth = width
    } else {
      throw CommandError("Invalid browser option")
    }
  }
}
