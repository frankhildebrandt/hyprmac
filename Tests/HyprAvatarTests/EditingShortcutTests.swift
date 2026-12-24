import AppKit
import Testing

@testable import HyprAvatarApp

@MainActor private func action(_ key: String, _ flags: NSEvent.ModifierFlags) throws -> String? {
  let event = try #require(
    NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
      context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: 0)
  )
  return event.editingAction.map(NSStringFromSelector)
}

/// The menu leaves all keys to the Lua file, so a text field has to know these itself.
@MainActor @Test func aTextCanBeEditedWithTheUsualKeys() throws {
  #expect(try action("v", .command) == "paste:")
  #expect(try action("c", .command) == "copy:")
  #expect(try action("Z", [.command, .shift]) == "redo:")
  #expect(try action("v", []) == nil)
  #expect(try action("v", [.command, .option]) == nil)
  #expect(try action("q", .command) == nil)
}
