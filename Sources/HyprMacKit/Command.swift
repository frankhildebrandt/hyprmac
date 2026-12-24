import Foundation
import HyprAvatarControl
import HyprBrowserControl
import HyprIPC

typealias Command = HyprIPC.Action

extension Command {
  var modes: [String] {
    name == "voice.context" ? VoiceCommand.contextModes : Self.switchModes
  }

  private static let switchModes = ["on", "off", "toggle"]
  private static let layouts = ["layout": Layout.allCases.map(\.rawValue)]
  private static let directions = ["direction": Direction.allCases.map(\.rawValue)]

  static let all = ToolApp.allCases.flatMap(\.actions)
  static let desktop = hostActions + UpdateCommand.actions("app")

  private static let hostActions = [
    Command("desktop.status", [], "List displays, workspaces, windows, settings and errors"),
    Command(
      "desktop.preview", ["enabled"], "Show target tile outlines during window moves and resizes"),
    Command("desktop.enable", ["enabled"], "Enable or pause automatic tiling"),
    Command(
      "desktop.reveal", ["mode"],
      "Expose the primary desktop icons along the right edge (on, off, toggle)",
      choices: ["mode": switchModes]),
    Command("desktop.refresh", [], "Rescan application windows and apply layouts"),
    Command("workspace.focus", ["workspace"], "Show a workspace, creating it if needed"),
    Command(
      "workspace.set_rule", ["workspace", "monitor", "layout"],
      "Set main, portrait or a display UUID and the initial layout until the next config reload",
      choices: layouts),
    Command(
      "workspace.clear_rule", ["workspace"],
      "Remove a rule until the next config reload, keeping the workspace in place"),
    Command(
      "workspace.set_apps", ["workspace", "apps"],
      "Set app rows on a workspace rule until reload. Use commas between rows, + between "
        + "bundle IDs and optional weight prefixes, e.g. 2:com.example.a,com.example.b+com.example.c",
      stringFields: ["apps"]),
    Command(
      "workspace.clear_apps", ["workspace"],
      "Remove fixed app rows until reload, keeping the display rule"),
    Command(
      WorkspaceStep.next.rawValue, [],
      "Cycle to the next occupied workspace on the active display and macOS desktop"),
    Command(
      WorkspaceStep.previous.rawValue, [],
      "Cycle to the previous occupied workspace on the active display and macOS desktop"),
    Command(
      WorkspaceStep.last.rawValue, [],
      "Return to the last workspace on the active display and macOS desktop, even if empty"),
    Command("window.focus", ["window"], "Focus by window ID, next, left, right, up or down"),
    Command(
      "window.activate", ["window"],
      "Bring any open window forward by ID, also a minimized one or while tiling is paused"),
    Command(
      "window.drop", ["window", "x", "y"],
      "Drop a window by ID or focused at a global screen point (top-left origin)"),
    Command(
      "window.resize", ["window", "x", "y", "width", "height"],
      "Resize a tile or floating window using a global target frame"),
    Command(
      "window.swap", ["window", "direction"], "Swap a tile with a neighbor on the same workspace",
      choices: directions),
    Command(
      "window.move_monitor", ["window", "direction"],
      "Send a visible window to the adjacent display and follow it", choices: directions),
    Command(
      "window.resize_step", ["window", "direction", "points"],
      "Resize in whole points (at least 2). Right/down grow, left/up shrink.", choices: directions),
    Command(
      "window.maximize", ["window", "mode"],
      "Temporarily maximize a visible window by ID or focused (on, off, toggle)",
      choices: ["mode": switchModes]),
    Command("window.move", ["window", "workspace"], "Send a window to another workspace"),
    Command("window.set_floating", ["window", "floating"], "Set floating by ID or focused"),
    Command("layout.set", ["layout"], "Choose master or dwindle", choices: layouts),
    Command("layout.ratio", ["ratio"], "Set the root or master share from 0.1 to 0.9"),
    Command(
      "animation.live_resize", ["bundle", "enabled"],
      "Resize a neighboring app directly during interaction, without capture"),
    Command(
      "animation.stream", ["bundle", "enabled"],
      "Enable or disable SCStream previews for one app until the next config reload"),
    Command("events.since", ["cursor"], "Read recent session events after a cursor, starting at 0"),
    Command("config.reload", [], "Reload local Lua configuration"),
    Command(
      "launcher.show", [], "Open the search for windows, Lua actions, tabs and apps, or close it"),
    Command(
      "launcher.list", [],
      "List what the search offers with the commands behind it, including private window titles"),
    Command(NamedAction.run, ["name"], "Run an action from the Lua configuration by its name"),
    Command("app.open", ["bundle"], "Open an installed app by bundle ID or bring it forward"),
    Command("app.login", ["enabled"], "Register or remove HyprMac as a macOS login item"),
    TerminalWindowCommand.new.action,
    TerminalToolCommand.action,
    TerminalWindowCommand.close.action,
    Command("app.permissions", [], "Open macOS Accessibility settings"),
    Command("app.screen_permissions", [], "Open macOS Screen Recording settings"),
    Command("app.quit", [], "Restore managed minimized windows and quit HyprMac"),
  ]

  static func validateBundle(_ bundle: String) throws {
    guard bundle.wholeMatch(of: /[a-zA-Z0-9._-]{1,256}/) != nil else {
      throw CommandError("Expected an exact app bundle ID")
    }
  }

  static func parse(_ args: [String]) throws -> Command {
    if args.first?.hasPrefix("browser.") == true {
      return try BrowserCommand.validatedAction(args)
    }
    if args.first?.hasPrefix("avatar.") == true {
      return try AvatarCommand.validated(args).action
    }
    guard let command = all.first(where: { $0.name == args.first }),
      args.count == command.fields.count + 1
    else { throw CommandError("Unknown command or invalid arguments") }
    if command.name.hasPrefix("voice.word.") {
      _ = try VoiceWordCommand(args)
      return command
    }
    if command.name == "workspace.set_apps" || command.name == "workspace.clear_apps" {
      try WorkspaceRule.validateName(args[1])
      if args.count == 3 { _ = try AppRow.parse(args[2]) }
      return command
    }
    guard args.dropFirst().allSatisfy({ !$0.isEmpty && $0.utf8.count <= 256 }) else {
      throw CommandError("Unknown command or invalid arguments")
    }
    if command.name == TerminalToolCommand.action.name { _ = try TerminalToolCommand(args[1]) }
    if command.name == TerminalScrollCommand.action.name { _ = try TerminalScrollCommand(args) }
    if command.name.hasPrefix("terminal.session.") { _ = try TerminalSessionCommand(args) }
    if command.name.hasPrefix("terminal.view.") { _ = try TerminalViewCommand(args) }
    for (field, value) in zip(command.fields, args.dropFirst()) {
      switch field {
      case "points":
        guard let step = Int(value), step > 1 else {
          throw CommandError("Expected at least two whole points")
        }
      case "direction":
        guard Direction(rawValue: value) != nil else {
          throw CommandError("Expected left, right, up or down")
        }
      case "mode":
        guard command.modes.contains(value) else {
          throw CommandError("Expected one of " + command.modes.joined(separator: ", "))
        }
      case "bundle": try validateBundle(value)
      case "monitor": _ = try WorkspaceRule(monitor: value)
      case "workspace"
      where command.name == "workspace.set_rule" || command.name == "workspace.clear_rule":
        try WorkspaceRule.validateName(value)
      case "enabled", "floating":
        guard Bool(value) != nil else { throw CommandError("Expected true or false") }
      case "width", "height":
        guard let size = Double(value), size.isFinite, size > 0 else {
          throw CommandError("Expected a positive size")
        }
      case "x", "y":
        guard Double(value)?.isFinite == true else {
          throw CommandError("Invalid screen coordinate")
        }
      case "layout":
        guard Layout(rawValue: value) != nil else {
          throw CommandError("Expected dwindle or master")
        }
      case "ratio":
        guard let ratio = Double(value), (0.1...0.9).contains(ratio) else {
          throw CommandError("Invalid ratio")
        }
      default: break
      }
    }
    return command
  }
}
