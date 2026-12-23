import Foundation
import HyprConfig
import HyprIPC
import Testing

@testable import HyprAvatarApp

extension AvatarSettings {
  static func read(from source: String) throws -> Self {
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    try source.write(to: file, atomically: true, encoding: .utf8)
    return try read(file)
  }
}

private func load(_ source: String) throws -> AvatarSettings { try .read(from: source) }

@Test func withoutAConfigurationNoShortcutIsTaken() throws {
  let settings = try AvatarSettings.read(URL(filePath: "/missing/config.lua"))
  #expect(settings.shortcuts.global.isEmpty && settings.shortcuts.local.isEmpty)
  #expect(settings.light == "holodeck" && settings.camera == .auto && settings.language == nil)
}

@Test func theShippedExampleLoads() throws {
  let example = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../Examples/avatar.lua")
  #expect(try AvatarSettings.read(example).lights.names.contains("showroom"))
}

@Test func anOwnLightCanBeDefinedAndUsedAtTheStart() throws {
  let settings = try load(
    ##"""
    option("light", "launch")
    option("camera", "half")
    option("language", "de")
    light("launch", {
      ambient = 0.3, backdrop = "#102030",
      spots = { { id = "key", x = -1.5, color = "#ffeecc" }, { id = "rim", z = -1 } },
    })
    """##)
  let start = try settings.start()
  #expect(start.light == "launch" && start.camera == .half && settings.language == .de)
  #expect(start.room.ambient == 0.3 && start.room.backdrop == "#102030")
  #expect(start.room.spots.map(\.id) == ["key", "rim"])
  #expect(start.room.spots[0].x == -1.5 && start.room.spots[0].color == "#ffeecc")
}

@Test func anOwnLightMayReplaceABuiltInOne() throws {
  let settings = try load(#"light("holodeck", { ambient = 0.7 })"#)
  #expect(try settings.start().room.ambient == 0.7)
}

@Test func shortcutsAreSplitIntoFocusedAndGlobalOnes() throws {
  let settings = try load(
    #"""
    bind("cmd+q", "avatar.quit")
    bind({ global = "ctrl+alt+w" }, "avatar.gesture", "wave")
    """#)
  #expect(settings.shortcuts.local == ["cmd+q": ["avatar.quit"]])
  #expect(settings.shortcuts.global == ["ctrl+alt+w": ["avatar.gesture", "wave"]])
}

@Test func theStageWindowAlsoTakesTheBareKeysOfAPresenterRemote() throws {
  let settings = try load(
    #"""
    bind("pagedown", "avatar.deck.go", "next")
    bind("left", "avatar.deck.go", "previous")
    """#)
  let keys = try FocusedKeys(settings.shortcuts.local)
  #expect(keys.match(121, flags: [.function]) == ["avatar.deck.go", "next"])
  #expect(keys.match(123, flags: [.function, .numericPad]) == ["avatar.deck.go", "previous"])
  #expect(keys.match(123, flags: [.command]) == nil)
}

@Test(arguments: [
  #"option("light", "missing")"#, #"option("camera", "back")"#, #"option("volume", 3)"#,
  #"light("two words", { ambient = 1 })"#, #"light("x", { ambient = 4 })"#, #"light("x", {})"#,
  #"light("x", { ambient = 0/0 })"#, #"light("x", { backdrop = "\"" })"#, #"light("x")"#,
  #"light("x", { ambient = 1 }) light("x", { ambient = 1 })"#,
  #"bind("cmd+q", "avatar.dance")"#, #"bind({ global = "q" }, "avatar.quit")"#,
  #"bind("cmd+q", "avatar.quit") bind({ global = "cmd+q" }, "avatar.quit")"#,
  #"bind("cmd+q", "voice.quit")"#,
])
func anInvalidConfigurationIsRejected(_ source: String) {
  #expect(throws: CommandError.self) { try load(source) }
}
