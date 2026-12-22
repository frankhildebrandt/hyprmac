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

  package private(set) var localBindings: [String: [String]] = [:]
  package private(set) var globalBindings: [String: [String]] = [:]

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
    var shortcuts = Set<Shortcut>()
    let rows = try LuaReader.read(url, declarations: declarations)
    for fields in rows where fields.first == "option" { try result.applyOption(fields) }
    for fields in rows where fields.first != "option" {
      switch (fields.first, fields.count) {
      case ("bind", 4...):
        let key = fields[2].lowercased()
        guard try shortcuts.insert(Shortcut(key)).inserted else {
          throw CommandError("Duplicate browser shortcut " + key)
        }
        let args = Array(fields.dropFirst(3))
        _ = try BrowserCommand.validatedAction(args)
        if fields[1] == "global" {
          result.globalBindings[key] = args
        } else {
          result.localBindings[key] = args
        }
      case ("workspace", 2):
        try BrowserCommand.checkName(fields[1])
        guard !result.workspaces.contains(fields[1]) else {
          throw CommandError("Duplicate browser workspace " + fields[1])
        }
        result.workspaces.append(fields[1])
      case ("window", 6):
        try BrowserCommand.checkName(fields[1])
        guard !result.windows.contains(where: { $0.name == fields[1] }) else {
          throw CommandError("Duplicate browser window " + fields[1])
        }
        let value = fields[3].isEmpty ? result.mode.rawValue : fields[3]
        guard let mode = BrowserMode(rawValue: value), let autostart = Bool(fields[4]),
          let restore = Bool(fields[5])
        else { throw CommandError("Invalid browser window options") }
        result.windows.append(
          WindowOptions(
            name: fields[1], workspace: fields[2], mode: mode, autostart: autostart,
            restore: restore))
      default: throw CommandError("Invalid browser declaration")
      }
    }
    for window in result.windows where window.workspace != "default" {
      guard result.workspaces.contains(window.workspace) else {
        throw CommandError("Undefined browser workspace " + window.workspace)
      }
    }
    return result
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
      throw CommandError("Invalid browser option " + fields[1])
    }
  }
}
