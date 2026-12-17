import CoreGraphics
import Testing

@testable import HyprMacKit

@Test func aFreshInstallIsPausedAndOnlyTheLastExplicitTilingChoiceSurvivesAReboot() throws {
  let desktop = Desktop()
  let legacy = try Snapshot(desktop: desktop, session: "old", minimized: []).data()
  #expect(try Snapshot.read(legacy, session: "new").resumeTiling == false)
  for enabled in [true, false] {
    let saved = Snapshot(desktop: desktop, session: "old", minimized: [], tiling: enabled)
    let recovered = try Snapshot.read(saved.data(), session: "new")
    #expect(recovered.resumeTiling == enabled)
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
