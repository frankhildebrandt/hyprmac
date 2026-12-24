import AppKit
import HyprVoice
import Testing

@Test @MainActor func theEditMenuGivesTextFieldsTheirUsualShortcuts() throws {
  let menu = try #require(NSMenu.editing().items.first?.submenu)
  let shortcuts = menu.items.filter { !$0.isSeparatorItem }.map {
    [$0.keyEquivalentModifierMask.contains(.shift) ? "shift" : "", $0.keyEquivalent]
      + [$0.action.map(NSStringFromSelector) ?? ""]
  }
  #expect(
    shortcuts == [
      ["", "z", "undo:"], ["shift", "z", "redo:"], ["", "x", "cut:"], ["", "c", "copy:"],
      ["", "v", "paste:"], ["", "a", "selectAll:"],
    ])
  #expect(
    menu.items.allSatisfy {
      $0.isSeparatorItem || ($0.target == nil && $0.keyEquivalentModifierMask.contains(.command))
    })
}
