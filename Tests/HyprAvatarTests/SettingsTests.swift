import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC
import Testing

@testable import HyprAvatarApp

extension AvatarSettings {
  static func read(from source: String, addons: [String: Addon] = [:]) throws -> Self {
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    try source.write(to: file, atomically: true, encoding: .utf8)
    return try read(file, addons: addons)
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

/// Every agent can read the message, and the file can hold the key of the voice.
@Test func aRejectedConfigurationNeverRepeatsItsValues() throws {
  let secret = "secret42"
  let lamp = Addon(manifest: try AddonManifest(addonManifest(secret)), revision: 1)
  let spots = "{ spots = { { id = '\(secret)' }, { id = '\(secret)' } } }"
  for source in [
    "option('\(secret)', 1)", "option('camera', '\(secret)')", "option('light', '\(secret)')",
    "option('language', '\(secret)')", "option('voice', '\(secret)')",
    "option('voice_key', '\(secret) x')", "option('gemini_key', '\(secret) x')",
    "option('elevenlabs_key', '\(secret) x')",
    "option('avatar', '\(secret)x')", "option('room', '\(secret)')",
    "option('design', '\(secret)x')",
    "light('\(secret) x', { ambient = 1 })", "light('x', { \(secret) = 1 })",
    "light('x', { backdrop = '\(secret)' })", "light('x', \(spots))",
    "light('x', { spots = { { id = 'key', \(secret) = 1 } } })",
    "light('x', { removeSpots = { '\(secret)' } })",
    "light('\(secret)', { ambient = 1 }) light('\(secret)', { ambient = 1 })",
    "light('\(secret)', { ambient = 1 }) option('light', 'x')",
    "voice({ model = '\(secret)' })", "voice({ language = '\(secret)' })",
    "voice({ voice = '\(secret)' })", "voice({ \(secret) = 'x' })", "voice({ '\(secret)' })",
    "watch('\(secret) x', { jira = { 'TEA' } })", "watch('x', { \(secret) = 1 })",
    "watch('x', { github = { '\(secret)' } })", "watch('x', { jira = { '\(secret)' } })",
    "prop('\(secret)x', {})", "prop('\(secret) x', {})", "prop('x', { addon = '\(secret)x' })",
    "prop('\(secret)', { \(secret) = 1 })", "prop('\(secret)', { x = '\(secret)' })",
    "prop('\(secret)', {}) prop('\(secret)', { addon = 'x' })",
    "bind('\(secret)', 'avatar.quit')", "bind('x', '\(secret)')",
    "bind('x', 'avatar.light', '\(secret) x')", "bind('x', 'avatar.mood', '\(secret)')",
    "bind('x', 'avatar.scene.set', '{\"\(secret)\":1}')",
    "bind('cmd+\(secret)', 'avatar.quit')",
  ] {
    let error = #expect(throws: CommandError.self, "\(source)") {
      try AvatarSettings.read(from: source, addons: [secret: lamp])
    }
    let message = error?.message ?? ""
    #expect(message.hasPrefix("config.lua:1: "), "\(source): \(message)")
    #expect(!message.contains(secret), "\(source): \(message)")
  }
}

/// The order of the declarations is free, but the message names the line that is wrong.
@Test func aRejectedConfigurationNamesTheLineAndTheAllowedValues() {
  for (source, message) in [
    ("option('camera', 'x')", "2: Expected camera as one of auto, "),
    ("option('lamp', 'x')", "2: Unknown option. Expected one of language, light, "),
    ("option('light', 'x')", "2: Unknown light. Expected one of holodeck, "),
    ("bind('cmd+q', 'avatar.quit')\nbind('cmd+q', 'avatar.quit')", "3: Duplicate shortcut"),
  ] {
    let error = #expect(throws: CommandError.self) {
      try load("option('language', 'de')\n\(source)\nlight('own', { ambient = 1 })")
    }
    #expect(error?.message.hasPrefix("config.lua:" + message) == true, "\(error?.message ?? "")")
  }
}
