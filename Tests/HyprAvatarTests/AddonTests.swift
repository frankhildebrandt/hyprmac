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
  #expect(try fixture.runtime.execute(["avatar.status"])["pendingAddons"] as? [String] == ["lamp"])
  #expect(fixture.questions.first?.manifests.map(\.id) == ["lamp"])
  fixture.questions[0].answer(true)
  #expect(try fixture.installed() == ["lamp"])
  #expect(try fixture.runtime.execute(["avatar.status"])["pendingAddons"] == nil)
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

@MainActor @Test func addonsThatArriveDuringAQuestionAreAskedForTogetherAfterwards() throws {
  let fixture = try started()
  defer { fixture.close() }
  for id in ["lamp", "wheel", "robot", "wheel"] {
    try fixture.runtime.execute(["avatar.addon.install", fixture.addon(id)])
  }
  #expect(fixture.questions.map { $0.manifests.map(\.id) } == [["lamp"]])
  let pending = try fixture.runtime.execute(["avatar.status"])["pendingAddons"] as? [String]
  #expect(pending == ["lamp", "robot", "wheel"])
  fixture.questions.removeFirst().answer(false)
  #expect(fixture.questions.map { $0.manifests.map(\.id) } == [["robot", "wheel"]])
  fixture.questions.removeFirst().answer(true)
  #expect(try fixture.installed() == ["robot", "wheel"] && fixture.questions.isEmpty)
}

@MainActor @Test func anOpenQuestionComesBackAfterARestart() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.addon.install", fixture.addon("lamp")])
  fixture.questions = []
  fixture.restart()
  try fixture.runtime.start()
  #expect(fixture.questions.first?.manifests.map(\.id) == ["lamp"])
  #expect(try fixture.installed().isEmpty)
  fixture.questions[0].answer(true)
  #expect(try fixture.installed() == ["lamp"])
}

@MainActor @Test func aNewerVersionDuringTheQuestionFollowsTheAnswer() throws {
  let fixture = try started()
  defer { fixture.close() }
  for text in ["first", "second"] {
    let folder = try fixture.addon("lamp", files: ["main.js": text])
    try fixture.runtime.execute(["avatar.addon.install", folder])
  }
  fixture.questions.removeFirst().answer(true)
  let main = fixture.environment.addons.appending(path: "lamp/main.js")
  #expect(try String(contentsOf: main, encoding: .utf8) == "second" && fixture.questions.isEmpty)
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
  let prompt = try #require(wheel["prompt"] as? String)
  let functions = try #require(wheel["functions"] as? [String: Message])
  #expect(Set(functions.keys) == ["fill", "draw", "spin", "light"])
  let fill = try #require(functions["fill"]?["parameters"] as? [String: Message])
  #expect(fill["entries"]?["default"] as? String == "1\n2\n3\n4\n5\n6\n7\n8")
  let spin = try #require(functions["spin"]?["parameters"] as? [String: Message])
  #expect(spin["field"]?["maximum"] as? Int == 12)
  for hint in ["fill", "entries", "Pizza", "Sushi", "draw", "spin"] {
    #expect(prompt.contains(hint))
  }
}

/// Figures and rooms describe their functions in the list of add-ons and keep the last call.
@MainActor @Test func aFigureIsIntroducedCalledAndBackAfterARestart() async throws {
  let fixture = try started()
  defer { fixture.close() }
  let robot = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../Examples/avatar-addons/tin-robot").standardized
  try fixture.runtime.execute(["avatar.addon.install", robot.path])
  fixture.questions.removeFirst().answer(true)
  func listed() async throws -> Message? {
    let reply = try await fixture.call("avatar.addon.list")
    return ((reply["result"] as? Message)?["addons"] as? [Message])?.first
  }
  let hidden = try #require(try await listed())
  #expect(hidden["onStage"] as? Bool == false)
  #expect((hidden["functions"] as? [String: Message])?["glow"]?["description"] != nil)
  try fixture.runtime.execute(["avatar.use", "tin-robot"])
  #expect(try await listed()?["onStage"] as? Bool == true)
  try fixture.runtime.execute(["avatar.addon.call", "tin-robot", "glow", #"{"level":0.2}"#])
  let before = try #require(fixture.shown.last?.figure)
  fixture.restart()
  try fixture.runtime.start()
  let after = try #require(fixture.shown.last?.figure)
  #expect(after.addon == "tin-robot" && after.calls == before.calls)
  #expect(after.calls?["glow"]?.values == ["level": .number(0.2)])
}

/// Scenes from before figures had functions.
@MainActor @Test func aSavedSceneWithoutCallsIsStillReadable() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.light", "stage"])
  #expect(!(try String(contentsOf: fixture.environment.scene, encoding: .utf8)).contains("calls"))
  fixture.restart()
  try fixture.runtime.start()
  #expect(fixture.shown.last?.light == "stage")
}

@MainActor @Test func theSceneIsBackAfterARestart() throws {
  let fixture = try started()
  defer { fixture.close() }
  let examples = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../Examples/avatar-addons").standardized
  let wheel = examples.appending(path: "lucky-wheel").path
  try fixture.runtime.execute(["avatar.addon.install", wheel])
  fixture.questions.removeFirst().answer(true)
  for args in [
    ["avatar.light", "stage"], ["avatar.move", "-1", "0.5"], ["avatar.camera", "wide"],
    ["avatar.prop.set", #"{"id":"left","addon":"lucky-wheel","x":-2}"#],
    ["avatar.prop.call", "left", "spin", #"{"field":3}"#],
  ] { try fixture.runtime.execute(args) }
  let before = try #require(fixture.shown.last)
  fixture.restart()
  try fixture.runtime.start()
  let after = try #require(fixture.shown.last)
  #expect(after.room == before.room && after.light == "stage" && after.camera == .wide)
  #expect(after.avatar == before.avatar)
  #expect(after.props.map(\.x) == [-2] && after.props[0].calls == before.props[0].calls)
}

@MainActor @Test func aRestartUsesTheCurrentLightAndSkipsRemovedAddons() throws {
  let fixture = try started(#"light("mine", { ambient = 0.5 })"#)
  defer { fixture.close() }
  try fixture.install("robot", "avatar")
  try fixture.runtime.execute(["avatar.use", "robot"])
  try fixture.runtime.execute(["avatar.light", "mine"])
  fixture.restart()
  try fixture.write(#"light("mine", { ambient = 0.9 })"#)
  try FileManager.default.removeItem(at: fixture.environment.addons.appending(path: "robot"))
  try fixture.runtime.start()
  #expect(fixture.shown.last?.room.ambient == 0.9 && fixture.shown.last?.figure == .axo)
}

@MainActor @Test func anUnreadableSavedSceneFallsBackToTheConfiguration() throws {
  let fixture = try started(#"option("light", "night")"#)
  defer { fixture.close() }
  fixture.restart()
  try "{".write(to: fixture.environment.scene, atomically: true, encoding: .utf8)
  try fixture.runtime.start()
  #expect(fixture.shown.last?.light == "night")
}

@MainActor @Test func aResetForgetsTheSavedScene() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.light", "stage"])
  try fixture.runtime.execute(["avatar.scene.reset"])
  fixture.restart()
  try fixture.runtime.start()
  #expect(fixture.shown.last?.light == "holodeck")
}

@MainActor @Test func anUpdateCannotTurnAFigureIntoARoom() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.install("foo", "avatar")
  let error = #expect(throws: CommandError.self) { try fixture.install("foo", "room") }
  #expect(
    error?.message
      == "foo is installed as avatar. Remove it first or choose another ID for the room."
  )
  #expect(fixture.runtime.addons.map(\.kind) == [.avatar])
}

@MainActor @Test func aRoomTellsWhereTheFigureCanStand() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let manifest =
    #"{"format":1,"id":"cabin","name":"Cabin","kind":"room","main":"main.js","prompt":"A cabin","space":{"minZ":-1.8,"maxZ":1.8}}"#
  let folder = try fixture.addon("cabin", "room", files: ["addon.json": manifest])
  try fixture.runtime.execute(["avatar.addon.install", folder])
  fixture.questions.removeFirst().answer(true)
  try fixture.install("robot", "avatar")
  let list = try fixture.runtime.execute(["avatar.addon.list"])["addons"] as? [Message] ?? []
  let space = try #require(list.first { $0["addon"] as? String == "cabin" }?["space"] as? Message)
  #expect(space["minZ"] as? Double == -1.8 && space["maxZ"] as? Double == 1.8)
  #expect(space["minX"] as? Double == Floor.x.lowerBound)
  #expect(list.first { $0["addon"] as? String == "robot" }?["space"] == nil)
}

/// Whoever has agreed waits for the add-on and would never learn why it does not come.
@MainActor @Test func anAddonThatFailsAfterTheAnswerIsNamedOnTheStage() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.addon.install", fixture.addon("foo", "avatar")])
  try fixture.runtime.execute(["avatar.addon.install", fixture.addon("foo", "room")])
  fixture.questions.removeFirst().answer(true)
  #expect(fixture.runtime.addons.map(\.kind) == [.avatar])
  let notice = try #require(fixture.shown.last?.notices?.first)
  #expect(notice.kind == .error && notice.title.contains("foo"))
  #expect(notice.text?.contains("installed as avatar") == true)
}

@MainActor @Test func theListTellsWhyAnAddonIsDamaged() throws {
  let fixture = try started()
  defer { fixture.close() }
  try fixture.install("lamp")
  let addons = fixture.environment.addons
  try FileManager.default.copyItem(
    at: addons.appending(path: "lamp"), to: addons.appending(path: "other"))
  try fixture.install("wheel")
  try FileManager.default.removeItem(at: addons.appending(path: "wheel/main.js"))
  fixture.restart()
  try fixture.runtime.start()
  let damaged = try fixture.runtime.execute(["avatar.addon.list"])["damaged"] as? [String: String]
  #expect(damaged?["wheel"] == "Missing main.js")
  #expect(damaged?["other"]?.contains("lamp") == true && damaged?.count == 2)
  try fixture.runtime.execute(["avatar.addon.remove", "other"])
  try fixture.runtime.execute(["avatar.addon.install", fixture.addon("wheel")])
  fixture.questions.removeFirst().answer(true)
  let list = try fixture.runtime.execute(["avatar.addon.list"])
  #expect((list["damaged"] as? [String: String])?.isEmpty == true)
}

@MainActor @Test func aFolderWithoutAReadableManifestNamesTheReason() throws {
  let fixture = try started()
  defer { fixture.close() }
  let folder = try fixture.addon("lamp")
  let manifest = URL(filePath: folder).appending(path: "addon.json")
  func reason() -> String {
    let error = #expect(throws: CommandError.self) {
      try fixture.runtime.execute(["avatar.addon.install", folder])
    }
    return error?.message ?? ""
  }
  try Data([0xFF, 0xFE, 0xFF]).write(to: manifest)
  let damaged = reason()
  try FileManager.default.removeItem(at: manifest)
  #expect(damaged != reason() && damaged.contains("addon.json"))
}
