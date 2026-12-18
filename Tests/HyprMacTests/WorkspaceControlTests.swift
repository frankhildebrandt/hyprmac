import Testing

@testable import HyprMacKit

extension NativeDesktopTests {
  @Test func cliAndMCPNavigateTheSameWorkspacesWithoutReservingNames() throws {
    for mcp in [false, true] {
      var d = Desktop()
      d.connect(screens, native: first)
      d.add("shell", on: "left")
      try d.execute(["workspace.focus", "next"])
      d.add("editor", on: "left")
      try d.execute(["workspace.focus", "last"])
      d.add("browser", on: "left")

      for (action, target) in [("next", "next"), ("previous", "last"), ("last", "next")] {
        let request =
          mcp
          ? #"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"workspace_\#(action)"}}"#
          : try Client.request(["workspace", action])
        let response = RPC.reply(request, mcp: mcp) { args in
          try d.execute(args)
          return ["accepted": true]
        }
        #expect(try RPC.decode(response ?? "")["result"] != nil)
        #expect(d.name == target)
        #expect(throws: CommandError.self) { try Client.request(["workspace", action, "extra"]) }
      }
    }
  }

  @Test func menuOffersOnlyPossibleStepsAndShowsTheirDestinations() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    func entries() -> [String: String] {
      let menu = MenuActions.entries(desktop: d, enabled: true, trusted: true)
      return Dictionary(
        uniqueKeysWithValues: menu.compactMap { item in
          guard item.args.count == 1, item.args[0].hasPrefix("workspace.") else { return nil }
          return (item.args[0], item.title)
        })
    }

    #expect(entries().isEmpty)
    try d.execute(["workspace.focus", "work"])
    #expect(entries() == ["workspace.last": "Last Used · 1"])
    for name in ["3", "10"] {
      d.add(name, on: "left")
      try d.execute(["window.move", name, name])
    }
    #expect(
      entries() == [
        "workspace.next": "Next · 3", "workspace.previous": "Previous · 10",
        "workspace.last": "Last Used · 1",
      ])
  }

  @Test func menuUsesTheSameNumericOrderAsKeyboardNavigation() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    for name in ["dev10", "10", "dev2"] { try d.execute(["workspace.focus", name]) }
    let menu = MenuActions.entries(desktop: d, enabled: true, trusted: true)
    let names = menu.filter { $0.args.first == "workspace.focus" }.map { $0.args[1] }
    #expect(names == ["1", "2", "3", "4", "10", "dev2", "dev10"])
  }

  @Test func navigationStatusShowsOnlyReachableDestinationsWithoutChangingFocus() throws {
    var d = Desktop()
    d.connect(screens, native: first)
    d.add("manual", on: "left")
    try d.execute(["window.move", "manual", "chat"])
    d.add("shell", on: "left")
    try d.execute(["workspace.focus", "empty"])
    try d.execute(["workspace.focus", "code"])

    let status = d.workspaceNavigationStatus(excluding: ["manual"])
    #expect(status == ["next": "1", "previous": "1", "last": "empty"])
    #expect(d.workspaceNavigationStatus(excluding: ["manual", "shell"]) == ["last": "empty"])
    #expect(d.name == "code")
  }
}
