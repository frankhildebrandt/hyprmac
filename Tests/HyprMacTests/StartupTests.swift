import CoreGraphics
import Testing

@testable import HyprMacKit

@Test func onlyTheLastExplicitTilingChoiceSurvivesAReboot() throws {
  let desktop = Desktop()
  for enabled in [true, false] {
    let saved = Snapshot(desktop: desktop, session: "old", minimized: [], tiling: enabled)
    let recovered = try Snapshot.read(saved.data(), session: "new")
    #expect(recovered.tiling == enabled)
  }
}

@Test func loginRegistrationIsAnExplicitBooleanActionInTheMenuCLIAndMCP() throws {
  for enabled in [true, false] {
    let values = ["app.login", String(!enabled)]
    let items = MenuActions.entries(
      desktop: Desktop(), enabled: false, trusted: false, loginEnabled: enabled)
    #expect(items.contains { $0.args == values })
    let request = try RPC.decode(Client.request(values))
    #expect(request["method"] as? String == "app.login")
    #expect(try Command.parse(values).fields == ["enabled"])
    #expect(try Command.parse(values).tool == "app_login")
  }
  #expect(throws: CommandError.self) { try Command.parse(["app.login", "yes"]) }
}
