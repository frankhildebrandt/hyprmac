import Foundation
import Testing

@testable import HyprMacKit

struct WorkspaceConfigTests {
  private func reload(_ source: String, into settings: inout Settings) throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    try source.write(to: url, atomically: true, encoding: .utf8)
    try settings.reload(url)
  }

  @Test func luaAssignsAnInitialLayoutAndMonitorToANamedWorkspace() throws {
    var settings = Settings()
    try reload(
      #"workspace("development", { monitor = "main", layout = "master" })"#, into: &settings)
    #expect(settings.workspaceRules["development"]?.monitor == "main")
    #expect(settings.workspaceRules["development"]?.layout == .master)
  }

  @Test func aNumberedWorkspaceDefaultsToDwindleAndUsesACanonicalDisplayID() throws {
    var settings = Settings()
    try reload(
      #"workspace(7, { monitor = "b02f1033-e4e0-4bdb-b4b2-f984a8a82c01" })"#, into: &settings)
    #expect(settings.workspaceRules["7"]?.monitor == "B02F1033-E4E0-4BDB-B4B2-F984A8A82C01")
    #expect(settings.workspaceRules["7"]?.layout == .dwindle)
  }

  @Test func statusReportsOrderedAppRowsWithEqualWeightsByDefault() throws {
    var settings = Settings()
    try reload(
      """
      workspace(6, {monitor = "portrait", apps = {
        "com.example.a", "com.example.b", {"com.example.c", "com.example.d"}
      }})
      """, into: &settings)
    let status = Desktop().workspaceRuleStatus(settings.workspaceRules, snapshot: nil)
    #expect(
      status["6"]?["apps"] as? [[String]]
        == [["com.example.a"], ["com.example.b"], ["com.example.c", "com.example.d"]])
    #expect(status["6"]?["weights"] as? [Double] == [1, 1, 1])
  }

  @Test func statusReportsTheDeclaredRelativeRowHeights() throws {
    var settings = Settings()
    try reload(
      """
      workspace(6, {monitor = "portrait", apps = {"a", "b", {"c", "d"}}, weights = {37, 37, 26}})
      """, into: &settings)
    let status = Desktop().workspaceRuleStatus(settings.workspaceRules, snapshot: nil)
    #expect(status["6"]?["weights"] as? [Double] == [37, 37, 26])
  }

  @Test(arguments: ["", ", apps = {'a'}"])
  func temporaryAppRowsKeepTheLuaWorkspacePriority(_ initial: String) throws {
    var settings = Settings()
    try reload(
      """
      workspace(6, {monitor = "main"\(initial)})
      rule("a", "extra", false)
      """, into: &settings)
    if !initial.isEmpty { try settings.apply(["workspace.clear_apps", "6"]) }
    try settings.apply(["workspace.set_rule", "6", "main", "dwindle"])
    try settings.apply(["workspace.set_apps", "6", "a,b"])
    var desktop = Desktop()
    let area = CGRect(x: 0, y: 0, width: 900, height: 900)
    desktop.connect(
      ["d": area], primary: "d", native: ["d": "work"], rules: settings.workspaceRules)
    for id in ["first", "second"] {
      desktop.discover(id, on: "d", bundle: "a", title: "", frame: area, rules: settings.rules)
    }
    #expect(desktop.owner(of: "first") == "6")
    #expect(desktop.owner(of: "second") == "extra")
  }

  @Test func aNewRuntimeWorkspaceRuleFollowsTheLuaWindowRules() throws {
    var settings = Settings()
    try reload(#"rule("a", "extra", false)"#, into: &settings)
    try settings.apply(["workspace.set_rule", "6", "main", "dwindle"])
    try settings.apply(["workspace.set_apps", "6", "a,b"])
    var desktop = Desktop()
    let area = CGRect(x: 0, y: 0, width: 900, height: 900)
    desktop.connect(
      ["d": area], primary: "d", native: ["d": "work"], rules: settings.workspaceRules)
    desktop.discover("first", on: "d", bundle: "a", title: "", frame: area, rules: settings.rules)
    #expect(desktop.owner(of: "first") == "extra")
  }

  @Test func appRowsFollowTheSameFirstMatchOrderAsTitleAndFloatingRules() throws {
    var settings = Settings()
    try reload(
      """
      rule("app", "", true, "Popup")
      workspace(6, {monitor = "main", apps = {"app"}})
      rule("app", "extra", false)
      """, into: &settings)
    var desktop = Desktop()
    let area = CGRect(x: 0, y: 0, width: 900, height: 900)
    desktop.connect(
      ["d": area], primary: "d", native: ["d": "work"], rules: settings.workspaceRules)
    for id in ["Popup", "first", "second"] {
      desktop.discover(id, on: "d", bundle: "app", title: id, frame: area, rules: settings.rules)
    }
    #expect(desktop.current.floating["Popup"] == area)
    #expect(desktop.owner(of: "first") == "6")
    #expect(desktop.owner(of: "second") == "extra")
  }

  @Test func anEarlierTitleExceptionOnTheSameWorkspaceLeavesTheAppPlaceFree() throws {
    var settings = Settings()
    try reload(
      """
      rule("app", "", false, "Auxiliary")
      workspace(6, {monitor = "main", apps = {"app"}})
      """, into: &settings)
    var desktop = Desktop()
    let area = CGRect(x: 0, y: 0, width: 900, height: 900)
    desktop.connect(
      ["d": area], primary: "d", native: ["d": "work"], rules: settings.workspaceRules)
    try desktop.execute(["workspace.focus", "6"])
    desktop.discover(
      "aux", on: "d", bundle: "app", title: "Auxiliary", frame: area, rules: settings.rules)
    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    desktop = try Snapshot.read(data, session: "boot").desktop
    desktop.connect(
      ["d": area], primary: "d", native: ["d": "work"], rules: settings.workspaceRules)
    desktop.discover(
      "aux", on: "d", bundle: "app", title: "New title", frame: area, rules: settings.rules)
    try desktop.execute(["workspace.focus", "1"])
    desktop.discover(
      "first", on: "d", bundle: "app", title: "Document", frame: area, rules: settings.rules)
    try desktop.execute(["workspace.focus", "6"])
    #expect(desktop.frames(gap: 0)["first"] == CGRect(x: 0, y: 0, width: 900, height: 450))
    #expect(desktop.frames(gap: 0)["aux"] == CGRect(x: 0, y: 450, width: 900, height: 450))
  }

  @Test(arguments: [
    "apps = false", "apps = {}", "apps = {{}}", "apps = {'a', [3] = 'b'}",
    "apps = {{'a', typo = 'b'}}", "apps = {{17}}", "apps = {'a+b'}", "apps = {'2:a'}",
    "apps = {'a,b'}", "apps = {''}", "apps = {'com.*'}", "apps = {string.rep('x', 257)}",
    "weights = {1}", "apps = {'a'}, weights = false", "apps = {'a'}, weights = {1, 2}",
    "apps = {'a'}, weights = {'1'}", "apps = {'a'}, weights = {1, x = 1}",
    "apps = {'a'}, weights = {0}", "apps = {'a'}, weights = {-1}",
    "apps = {'a'}, weights = {math.huge}", "apps = {'a'}, weights = {0 / 0}",
  ])
  func invalidAppRowsKeepThePreviousAssignment(_ options: String) throws {
    var settings = Settings()
    try reload("workspace(6, {monitor = 'portrait', apps = {'app'}})", into: &settings)
    let baseline = settings.workspaceRules
    #expect(throws: CommandError.self) {
      try reload("workspace(6, {monitor = 'main', \(options)})", into: &settings)
    }
    #expect(settings.workspaceRules == baseline)
  }

  @Test(arguments: [
    "workspace(6, {monitor = 'portrait', apps = {'a', {'a', 'b'}}})",
    """
    workspace(6, {monitor = 'portrait', apps = {'a'}})
    workspace(7, {monitor = 'main', apps = {'a'}})
    """,
  ])
  func eachBundleCanHaveOnlyOneFixedPlace(_ source: String) throws {
    var settings = Settings()
    #expect(throws: CommandError.self) { try reload(source, into: &settings) }
    #expect(settings.workspaceRules.isEmpty)
  }

  @Test(arguments: [
    "workspace('', { monitor = 'main' })",
    "workspace(nil, { monitor = 'main' })",
    "workspace(string.rep('x', 257), { monitor = 'main' })",
    "workspace('web', {})",
    "workspace('web', { monitor = 'portriat' })",
    "workspace('web', { monitor = 'main', layout = 'grid' })",
    "workspace('web', { monitor = 'main', layout = false })",
    "workspace('web', { monitor = 'main', layuot = 'master' })",
    "workspace('web', { monitor = 'main' }, 'extra')",
    "workspace(2, { monitor = 'main' }) workspace('2', { monitor = 'portrait' })",
  ])
  func invalidWorkspaceDeclarationsLeaveTheLastConfigActive(_ invalid: String) throws {
    var settings = Settings()
    try reload("workspace('chat', { monitor = 'portrait' })", into: &settings)
    #expect(throws: CommandError.self) {
      try reload("option('gap', 30) " + invalid, into: &settings)
    }
    #expect(settings.workspaceRules["chat"]?.monitor == "portrait")
    #expect(settings.gap == 8)
  }

  @Test(arguments: [true, false])
  func cliAndMCPAddressesShareTheSameRuleParameters(_ mcp: Bool) throws {
    let calls = [
      (
        ["workspace", "set_rule", "web", "portrait", "master"],
        #"{"workspace":"web","monitor":"portrait","layout":"master"}"#
      ),
      (["workspace", "clear_rule", "web"], #"{"workspace":"web"}"#),
    ]
    for (cli, json) in calls {
      let method = "workspace_" + cli[1]
      let request =
        mcp
        ? #"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"\#(method)","arguments":\#(json)}}"#
        : try Client.request(cli)
      var received: [String] = []
      let reply = RPC.reply(request, mcp: mcp) { args in
        received = args
        return ["accepted": true]
      }
      #expect(try RPC.decode(reply ?? "")["result"] != nil)
      #expect(received == ["workspace." + cli[1]] + cli.dropFirst(2))
    }
    #expect(throws: CommandError.self) {
      try Client.request(["workspace", "set_rule", "web", "screen 4", "master"])
    }
  }

  @Test func temporaryRulesYieldOnlyToASuccessfulLuaReload() throws {
    var settings = Settings()
    let file = "workspace('web', { monitor = 'main' })"
    try reload(file, into: &settings)
    try settings.apply(["workspace.set_rule", "web", "portrait", "master"])
    #expect(settings.workspaceRules["web"]?.layout == .master)
    #expect(throws: CommandError.self) {
      try reload("workspace('web', { monitor = 'side' })", into: &settings)
    }
    #expect(settings.workspaceRules["web"]?.monitor == "portrait")
    try settings.apply(["workspace.clear_rule", "web"])
    #expect(settings.workspaceRules.isEmpty)
    try reload(file, into: &settings)
    #expect(settings.workspaceRules["web"]?.monitor == "main")
  }

  @Test func mcpAdvertisesTheAllowedInitialLayoutsAndMonitorSelectors() throws {
    let schema = try #require(Command.all.first { $0.tool == "workspace_set_rule" }?.schema)
    let input = try #require(schema["inputSchema"] as? Object)
    let fields = try #require(input["properties"] as? [String: Object])
    #expect(fields["layout"]?["enum"] as? [String] == ["dwindle", "master"])
    #expect((fields["monitor"]?["description"] as? String)?.contains("portrait") == true)
  }

  @Test(arguments: ["   ", "a\nb", "\t", ""])
  func workspaceRulesRequireVisibleNamesWithoutControlCharacters(_ name: String) throws {
    var settings = Settings()
    #expect(throws: CommandError.self) {
      try reload("workspace([[\(name)]], { monitor = 'main' })", into: &settings)
    }
    #expect(throws: CommandError.self) {
      try Client.request(["workspace", "set_rule", name, "main", "master"])
    }
    #expect(throws: CommandError.self) {
      try Client.request(["workspace", "clear_rule", name])
    }
  }
}
