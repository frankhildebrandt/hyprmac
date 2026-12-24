import AppKit
import HyprWindowing
import Testing

@MainActor private func action(_ key: String, _ flags: NSEvent.ModifierFlags) throws -> String? {
  let event = try #require(
    NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
      context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: 0)
  )
  return event.editingAction.map(NSStringFromSelector)
}

@MainActor
@Test(arguments: [
  ("a", "selectAll:"), ("c", "copy:"), ("v", "paste:"), ("x", "cut:"), ("z", "undo:"),
])
func editingKeysWorkWithAndWithoutCapsLock(_ key: String, _ expected: String) throws {
  #expect(try action(key, .command) == expected)
  #expect(try action(key.uppercased(), [.command, .capsLock]) == expected)
}

@MainActor @Test func otherShortcutsAreNotTakenForEditing() throws {
  #expect(try action("Z", [.command, .shift]) == "redo:")
  #expect(try action("v", []) == nil)
  #expect(try action("v", [.command, .option]) == nil)
  #expect(try action("V", [.command, .shift]) == nil)
  #expect(try action("q", .command) == nil)
}
