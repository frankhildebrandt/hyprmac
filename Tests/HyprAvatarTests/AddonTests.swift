import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor private func started(_ config: String? = nil) throws -> RuntimeFixture {
  let fixture = try RuntimeFixture(config: config)
  try fixture.runtime.start()
  return fixture
}

@MainActor @Test func aNewAddonNeedsTheConsentOfTheUser() throws {
  let fixture = try started()
  defer { fixture.close() }
  let reply = try fixture.runtime.execute(["avatar.addon.install", fixture.addon("lamp")])
  #expect(reply["confirmationRequired"] as? Bool == true)
  #expect(try fixture.installed().isEmpty)
  #expect(try fixture.runtime.execute(["avatar.status"])["pendingAddon"] as? String == "lamp")
  #expect(fixture.questions.first?.manifest.id == "lamp")
  fixture.questions[0].answer(true)
  #expect(try fixture.installed() == ["lamp"])
  #expect(try fixture.runtime.execute(["avatar.status"])["pendingAddon"] == nil)
}

@MainActor @Test func aDeclinedAddonLeavesNothingBehind() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.addon.install", fixture.addon("lamp")])
  fixture.questions[0].answer(false)
  #expect(try fixture.installed().isEmpty)
  let left = try FileManager.default.contentsOfDirectory(atPath: fixture.environment.addons.path)
  #expect(left.isEmpty)
}

@MainActor @Test func onlyOneQuestionIsOpenAtATime() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.addon.install", fixture.addon("lamp")])
  #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.addon.install", fixture.addon("wheel")])
  }
}

@MainActor @Test func whatTheUserConfirmedIsWhatIsInstalled() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.runtime.execute([
    "avatar.addon.install", fixture.addon("lamp", files: ["main.js": "first"]),
  ])
  _ = try fixture.addon("lamp", files: ["main.js": "second"])
  fixture.questions[0].answer(true)
  let main = fixture.environment.addons.appending(path: "lamp/main.js")
  #expect(try String(contentsOf: main, encoding: .utf8) == "first")
}

@MainActor @Test func anUpdateReachesTheStageWithoutAnotherQuestion() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.install("lamp")
  try fixture.runtime.execute(["avatar.prop.set", #"{"id":"lamp","x":2}"#])
  let before = try #require(fixture.shown.last?.props.first)
  let reply = try fixture.runtime.execute(["avatar.addon.install", fixture.addon("lamp")])
  #expect(reply["confirmationRequired"] as? Bool == false && fixture.questions.isEmpty)
  let after = try #require(fixture.shown.last?.props.first)
  #expect(after.source != before.source && after.x == 2)
}

@MainActor @Test func aRemovedAddonLeavesTheStageAndTheDisk() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.install("robot", "avatar")
  try fixture.runtime.execute(["avatar.use", "robot"])
  try fixture.runtime.execute(["avatar.addon.remove", "robot"])
  #expect(fixture.shown.last?.figure == .axo)
  #expect(try fixture.installed().isEmpty)
  #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.addon.remove", "robot"])
  }
}

@MainActor @Test func installedAddonsAreBackAfterARestart() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.install("lamp")
  fixture.runtime.stop()
  try fixture.runtime.start()
  #expect(try fixture.installed() == ["lamp"])
}

@MainActor
@Test(arguments: [
  (["addon.json": ""], "addon.json"), (["main.js": ""], "main.js"),
  (["page.html": "<p>"], "page.html"), (["addon.json": "{}"], "format"),
])
func aFolderThatIsNotAnAddonNamesTheReason(_ files: [String: String], _ reason: String) throws {
  let fixture = try started()
  defer { fixture.close() }
  let folder = try fixture.addon("lamp", files: files)
  let error = #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.addon.install", folder])
  }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
  #expect(fixture.questions.isEmpty)
}

@MainActor @Test func aLinkCannotBringInOtherFiles() throws {
  let fixture = try started()
  defer { fixture.close() }
  let folder = try fixture.addon("lamp")
  try FileManager.default.createSymbolicLink(
    atPath: folder + "/secret.json", withDestinationPath: "/etc/hosts")
  #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.addon.install", folder])
  }
}

@MainActor @Test func theConfigurationSetsUpAFigureARoomAndProps() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.install("robot", "avatar")
  try fixture.install("loft", "room")
  try fixture.install("lamp")
  try fixture.write(
    """
    option("avatar", "robot")
    option("room", "loft")
    prop("left", { addon = "lamp", x = -1.5 })
    prop("lamp", { z = 1 })
    """)
  try fixture.runtime.execute(["avatar.reload"])
  try fixture.runtime.execute(["avatar.scene.reset"])
  let stage = try #require(fixture.shown.last)
  #expect(stage.figure.addon == "robot" && stage.place.addon == "loft")
  #expect(stage.props.map(\.id) == ["left", "lamp"] && stage.props[0].x == -1.5)
}

@MainActor @Test func aConfigurationThatWaitedForItsAddonAppliesAfterTheInstallation() throws {
  let fixture = try started(#"option("avatar", "robot")"#)
  defer { fixture.close() }
  let error = try fixture.runtime.execute(["avatar.status"])["configError"] as? String
  #expect(error?.contains("robot") == true)
  try fixture.install("robot", "avatar")
  #expect(try fixture.runtime.execute(["avatar.status"])["configError"] == nil)
  try fixture.runtime.execute(["avatar.scene.reset"])
  #expect(fixture.shown.last?.figure.addon == "robot")
}

/// One request tells an agent which props exist, what each is for and how to call it.
@MainActor @Test func aListIntroducesEveryPropWithItsPromptAndFunctions() async throws {
  let fixture = try started()
  defer { fixture.close() }
  let examples = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../Examples/avatar-addons").standardized
  for id in ["lucky-wheel", "tin-robot"] {
    try fixture.runtime.execute(["avatar.addon.install", examples.appending(path: id).path])
    fixture.questions.removeFirst().answer(true)
  }
  try fixture.runtime.execute(["avatar.prop.set", #"{"id":"left","addon":"lucky-wheel"}"#])
  let reply = try await fixture.call("avatar.prop.list")
  let props = try #require((reply["result"] as? Message)?["props"] as? [Message])
  #expect(props.count == 1)
  let wheel = try #require(props.first)
  #expect(wheel["addon"] as? String == "lucky-wheel" && wheel["onStage"] as? [String] == ["left"])
  #expect((wheel["prompt"] as? String)?.isEmpty == false)
  let spin = try #require((wheel["functions"] as? [String: Message])?["spin"])
  #expect((spin["parameters"] as? [String: Message])?["field"]?["maximum"] as? Int == 8)
}
