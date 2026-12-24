import Foundation
import HyprIPC

package enum LocationTarget: String, CaseIterable, Sendable {
  case current, new
}

package enum PinScope: String, CaseIterable, Codable, Sendable {
  case workspace, window
}

package enum EditOperation: String, CaseIterable, Sendable {
  case undo, redo, cut, copy, paste
  case selectAll = "select_all"
}

package enum BrowserCommand: String, CaseIterable, Sendable {
  case openWebT3 = "browser.t3.open_web"
  case searchT3 = "browser.t3.search"
  case connectT3 = "browser.t3.connect"
  case disconnectT3 = "browser.t3.disconnect"
  case statusT3 = "browser.t3.status"
  case refreshT3 = "browser.t3.refresh"
  case sendT3 = "browser.t3.send"
  case projectsT3 = "browser.t3.projects"
  case threadsT3 = "browser.t3.threads"
  case catalogT3 = "browser.t3.catalog"
  case chooseT3 = "browser.t3.choose"
  case launchT3 = "browser.t3.launch"
  case earlierT3 = "browser.t3.earlier"
  case originT3 = "browser.t3.origin"
  case receiptT3 = "browser.t3.receipt"
  case reviewedT3 = "browser.t3.reviewed"
  case lookupT3 = "browser.t3.lookup"
  case openT3 = "browser.t3.open"
  case viewMode = "browser.window.mode"
  case openLink = "browser.link.open"
  case newWindow = "browser.window.new"
  case closeWindow = "browser.window.close"
  case resolveClose = "browser.window.resolve_close"
  case rename = "browser.window.rename"
  case toggle = "browser.window.toggle"
  case status = "browser.status"
  case createWorkspace = "browser.workspace.create"
  case switchWorkspace = "browser.workspace.switch"
  case newTab = "browser.tab.new"
  case open = "browser.tab.open"
  case select = "browser.tab.select"
  case pin = "browser.tab.pin"
  case unpin = "browser.tab.unpin"
  case configurePin = "browser.tab.configure_pin"
  case openPinStart = "browser.tab.open_start"
  case closeTab = "browser.tab.close"
  case next = "browser.tab.next"
  case previous = "browser.tab.previous"
  case search = "browser.tab.search"
  case listTabs = "browser.tab.list"
  case navigate = "browser.navigate"
  case back = "browser.back"
  case forward = "browser.forward"
  case reload = "browser.reload"
  case stop = "browser.stop"
  case edit = "browser.edit"
  case address = "browser.address"
  case showLocation = "browser.location.show"
  case openLocation = "browser.location.open"
  case cancelLocation = "browser.location.cancel"
  case reloadConfig = "browser.config.reload"
  case quit = "browser.quit"
  case activate = "browser.window.activate"

  private static let choices = [
    "decision": ["cancel", "discard"], "placement": ["tab", "window"], "page": ["first", "next"],
    "scope": PinScope.allCases.map(\.rawValue),
    "destination": LocationTarget.allCases.map(\.rawValue),
    "operation": EditOperation.allCases.map(\.rawValue),
    "view": BrowserMode.allCases.map(\.rawValue) + ["configured"],
  ]

  private func spec(_ fields: [String], _ description: String) -> Action {
    Action(
      rawValue, fields, description, stringFields: Set(fields).subtracting(["offset"]),
      choices: Self.choices)
  }

  package var action: Action {
    switch self {
    case .openWebT3:
      spec(
        ["window", "destination", "input"],
        "Open a thread link or search result key in the running local T3 desktop's web app")
    case .searchT3:
      spec(
        ["window", "query"],
        "Search private titles and projects on the local T3 desktop. Use @t3 for recent threads")
    case .connectT3:
      spec(["window", "endpoint"], "Request T3 authorization for the active profile")
    case .disconnectT3: spec(["window"], "Disconnect T3 and clear this profile's in-memory content")
    case .statusT3:
      spec(["window"], "Check the active profile and any selected T3 view without message contents")
    case .refreshT3: spec(["window"], "Read the current T3 thread into the selected native view")
    case .sendT3:
      spec(
        ["window", "tab", "message"],
        "Submit one message to the selected T3 tab by UUID. Check status for delivery")
    case .projectsT3: spec(["window", "page"], "Fetch the first or next T3 project page")
    case .threadsT3:
      spec(
        ["window", "key", "page"], "Fetch the first or next thread page for a listed T3 project")
    case .catalogT3:
      spec(
        ["window"],
        "List the last requested projects and threads, including private titles and temporary keys")
    case .chooseT3:
      spec(["window", "placement", "key"], "Open a listed thread by its temporary key")
    case .launchT3:
      spec(
        ["window", "key", "message"],
        "Start one T3 thread in a listed project. Check catalog for the returned thread key")
    case .earlierT3: spec(["window"], "Load older messages in the selected T3 view")
    case .originT3: spec(["window"], "Switch to the selected T3 pin's original profile")
    case .receiptT3:
      spec(
        ["window", "requestID"], "Check the last T3 write by request UUID without sending again")
    case .reviewedT3:
      spec(
        ["window", "requestID"],
        "Unlock writes after manually checking this unconfirmed request. Never retries it")
    case .lookupT3:
      spec(
        ["window", "requestID"],
        "Look up an unconfirmed T3 launch by its original UUID without retrying")
    case .openT3:
      spec(
        ["window", "placement", "link"], "Open a T3 v2 thread in a native tab or dedicated window")
    case .viewMode:
      spec(["window", "view"], "Set the window view or return to the configured mode")
    case .openLink:
      spec(["target", "url"], "Open an HTTP(S) link in new_window, new_tab or window:<name>")
    case .newWindow: spec([], "Open a new unnamed browser window")
    case .closeWindow: spec(["window"], "Close a browser window and keep its named session")
    case .resolveClose:
      spec(
        ["request", "decision"],
        "Cancel a pending close or explicitly discard the unnamed window's tabs")
    case .rename: spec(["window", "name"], "Set the unique name of a browser window")
    case .toggle: spec(["window"], "Hide or reveal a browser window, reopening it if closed")
    case .status: spec([], "List browser windows and profiles without page contents")
    case .createWorkspace: spec(["workspace"], "Create a persistent browser profile")
    case .switchWorkspace:
      spec(["window", "workspace"], "Switch one browser window to a different profile")
    case .newTab: spec(["window"], "Select a new blank tab")
    case .open: spec(["window", "address"], "Open an HTTP(S) address in a new tab")
    case .select: spec(["window", "tab"], "Select a tab by UUID")
    case .pin: spec(["window", "tab", "scope"], "Pin a tab to its workspace or window")
    case .unpin: spec(["window", "tab"], "Keep the tab as a normal tab in its original workspace")
    case .configurePin:
      spec(
        ["window", "tab", "start", "name", "icon"],
        "Set a pin's start URL, name and icon. Use empty strings to clear its name or icon")
    case .openPinStart:
      spec(["window", "tab"], "Open the pin's start URL in a normal tab of its original workspace")
    case .closeTab:
      spec(
        ["window", "tab"], "Unload a pin or close a tab and its window if no tabs remain visible")
    case .next: spec(["window"], "Select the next tab, wrapping at the end")
    case .previous: spec(["window"], "Select the previous tab, wrapping at the start")
    case .search:
      spec(
        ["window", "query", "offset"], "Filter visible tabs and pins locally by name, title or URL")
    case .listTabs:
      spec(
        ["window", "offset"],
        "Return 20 tab titles and addresses for a window, starting at offset 0")
    case .navigate: spec(["window", "address"], "Navigate the selected tab or open the first one")
    case .back: spec(["window"], "Go back on the selected page")
    case .forward: spec(["window"], "Go forward on the selected page")
    case .reload: spec(["window"], "Reload the selected page")
    case .stop: spec(["window"], "Stop loading the selected page")
    case .edit:
      spec(["window", "operation"], "Edit the foreground selection using a standard menu action")
    case .address: spec(["window"], "Focus the address field in a browser window")
    case .showLocation:
      spec(["window", "destination"], "Show the location bar for the current tab or a new one")
    case .openLocation:
      spec(
        ["window", "destination", "input"],
        "Open an address or search the web. T3 v2 links open native tabs. Use browser.t3.open_web for the local web app"
      )
    case .cancelLocation:
      spec(["window"], "Dismiss the location bar without changing the open tabs")
    case .reloadConfig: spec([], "Reload browser Lua settings and bindings")
    case .quit: spec([], "Quit the browser, preserving open sessions")
    case .activate: spec(["window"], "Open or focus a browser window by name or UUID")
    }
  }

  package static let actions = allCases.map(\.action) + UpdateCommand.actions("browser")

  package static func reply(
    _ text: String, execute: ([String]) throws -> Message
  ) -> String? {
    Wire.reply(
      text, commands: actions, app: .browser,
      validate: { _, args in _ = try validatedAction(args) },
      execute: execute)
  }

  package static func validatedAction(_ args: [String]) throws -> Action {
    if try UpdateCommand(args, domain: "browser") != nil,
      let action = actions.first(where: { $0.name == args.first })
    {
      return action
    }
    return try parse(args).action
  }

  package static func parse(_ args: [String]) throws -> Self {
    guard let name = args.first, let command = Self(rawValue: name),
      case let action = command.action, args.count == action.fields.count + 1
    else { throw CommandError("Unknown browser command or invalid arguments") }
    for (field, value) in zip(action.fields, args.dropFirst())
    where try !action.checkChoice(field, value) {
      try command.validate(field: field, value: value)
    }
    return command
  }
}
