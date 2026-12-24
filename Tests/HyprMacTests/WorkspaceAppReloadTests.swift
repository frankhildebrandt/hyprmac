import Foundation
import Testing

@testable import HyprMacKit

extension WorkspaceAppTests {
  @Test func movingAPreviouslyMatchedAuxiliaryWindowDoesNotClaimTheMainPlace() throws {
    var settings = Settings()
    try settings.apply(["rule", "a", "", "false", "Aux"])
    var desktop = Desktop()
    desktop.connect(displays, native: native)
    desktop.discover(
      "aux", on: "main", bundle: "a", title: "Aux", frame: wide, rules: settings.rules)
    try settings.apply(["workspace", "6", "portrait", "dwindle", "a,b"])
    desktop.connect(displays, primary: "main", native: native, rules: settings.workspaceRules)
    desktop.discover(
      "aux", on: "main", bundle: "a", title: "New", frame: wide, rules: settings.rules)
    #expect(desktop.owner(of: "aux") == "1")
    try desktop.execute(["window.move", "aux", "6"])
    desktop.discover(
      "doc", on: "main", bundle: "a", title: "Doc", frame: wide, rules: settings.rules)
    #expect(desktop.owner(of: "doc") == "6")
  }

  @Test func aPreviouslyMatchedExceptionKeepsItsDecisionWhenAppRowsAreAdded() throws {
    var settings = Settings()
    try settings.apply(["rule", "a", "6", "false", "Aux"])
    var desktop = Desktop()
    desktop.connect(displays, native: native)
    desktop.discover(
      "aux", on: "main", bundle: "a", title: "Aux", frame: wide, rules: settings.rules)
    try settings.apply(["workspace", "6", "main", "dwindle", "a,b"])
    desktop.connect(displays, primary: "main", native: native, rules: settings.workspaceRules)
    desktop.discover(
      "doc", on: "main", bundle: "a", title: "Doc", frame: wide, rules: settings.rules)
    #expect(desktop.owner(of: "doc") == "6")
    desktop.discover(
      "aux", on: "main", bundle: "a", title: "New", frame: wide, rules: settings.rules)
    try desktop.execute(["workspace.focus", "6"])
    #expect(desktop.frames(gap: 0)["doc"]?.minY == 0)
  }

  @Test func aNewArrivalCannotRaceAnUnclassifiedResidentOnReload() throws {
    var settings = Settings()
    try settings.apply(["workspace", "6", "portrait", "dwindle"])
    var desktop = Desktop()
    desktop.connect(displays, primary: "main", native: native, rules: settings.workspaceRules)
    try desktop.execute(["workspace.focus", "6"])
    open("resident", in: &desktop, bundle: "a", on: "side")
    try settings.apply(["rule", "a", "", "false", "Aux"])
    try settings.apply(["workspace.clear_rule", "6"])
    try settings.apply(["workspace", "6", "portrait", "dwindle", "a,b"])
    desktop.connect(displays, primary: "main", native: native, rules: settings.workspaceRules)
    let scan = desktop.orderedForDiscovery(["arrival", "resident"], by: \.self)
    for id in scan {
      let title = id == "resident" ? "Aux" : "Document"
      desktop.discover(
        id, on: "main", bundle: "a", title: title, frame: wide, rules: settings.rules)
    }
    #expect(desktop.owner(of: "arrival") == "6")
  }

  @Test(arguments: [false, true])
  func aNewAppListChecksKnownAuxiliaryWindowsOnce(_ existingRule: Bool) throws {
    var settings = Settings()
    if existingRule { try settings.apply(["rule", "a", "", "false", "Aux"]) }
    var desktop = Desktop()
    desktop.connect(displays, native: native)
    try desktop.execute(["workspace.focus", "2"])
    try desktop.execute(["workspace.focus", "6"])
    desktop.discover(
      "aux", on: "side", bundle: "a", title: "Aux", frame: tall, rules: settings.rules)
    if !existingRule { try settings.apply(["rule", "a", "", "false", "Aux"]) }
    try settings.apply(["workspace", "6", "portrait", "dwindle", "a,b"])
    desktop.connect(displays, primary: "main", native: native, rules: settings.workspaceRules)
    desktop.discover(
      "aux", on: "side", bundle: "a", title: "Aux", frame: tall, rules: settings.rules)
    desktop.connect(displays, primary: "main", native: native, rules: settings.workspaceRules)
    desktop.discover(
      "aux", on: "side", bundle: "a", title: "New", frame: tall, rules: settings.rules)
    desktop.discover(
      "doc", on: "main", bundle: "a", title: "Doc", frame: wide, rules: settings.rules)
    #expect(desktop.frames(gap: 0)["doc"] == CGRect(x: 1200, y: 0, width: 800, height: 600))
    #expect(desktop.frames(gap: 0)["aux"]?.minY == 600)
  }
}
