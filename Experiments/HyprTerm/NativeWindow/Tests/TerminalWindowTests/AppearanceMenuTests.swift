import AppKit
import HyprIPC
import TerminalWindow
import Testing

@Test @MainActor
func theViewMenuOffersBackgroundColorsAndFontWithoutReservingKeys() throws {
  let settings = WindowSettings(config: URL(filePath: "/dev/null"))
  let menu = terminalMenu(settings)
  let view = try #require(menu.item(withTitle: "View")?.submenu)
  #expect(view.items.map(\.title) == ["Background…", "Colors…", "Font…"])
  #expect(view.items.allSatisfy { $0.keyEquivalent.isEmpty && $0.action != nil })
  let app = try #require(menu.items.first?.submenu)
  #expect(app.item(withTitle: "Settings…")?.action == view.items.first?.action)
}

@Test @MainActor
func theViewMenuOpensEachSectionAndSettingsReturnsToTheLastOne() throws {
  let app = NSApplication.shared
  try #require(app.windows.isEmpty)
  defer { #expect(app.windows.isEmpty) }
  var chosen: [AppearanceSection] = []
  let menu = terminalMenu(WindowSettings(config: URL(filePath: "/dev/null"))) { chosen.append($0) }
  let view = try #require(menu.item(withTitle: "View")?.submenu)
  let application = try #require(menu.items.first?.submenu)
  for title in ["Background…", "Colors…", "Font…"] {
    let index = view.indexOfItem(withTitle: title)
    try #require(index >= 0)
    view.performActionForItem(at: index)
  }
  let settings = application.indexOfItem(withTitle: "Settings…")
  try #require(settings >= 0)
  application.performActionForItem(at: settings)
  #expect(chosen == [.background, .colors, .font, .font])
}

@Test @MainActor
func theShaderPickerGroupsEveryEffectOnceWithoutIncludingOffAndRandom() {
  let sections = AppearanceChoices.shaders
  let effects = sections.flatMap(\.effects)
  #expect(!sections.isEmpty)
  #expect(sections.allSatisfy { !$0.effects.isEmpty && !$0.title.isEmpty })
  #expect(Set(effects) == Set(WindowSettings.BackgroundShader.allCases.filter(\.isEffect)))
  #expect(Set(effects).count == effects.count)
  #expect(sections.first?.effects.contains(.hotPinkClouds) == true)
}

@Test @MainActor
func theFontPickerContainsUsableMonospacedFamiliesOnly() throws {
  let families = AppearanceChoices.fonts
  #expect(families.contains("Menlo"))
  #expect(!families.contains("Helvetica"))
  #expect(Set(families).count == families.count)
  var appearance = TerminalAppearance()
  for family in families {
    try appearance.set(.family, to: family)
    #expect(appearance.fontFamily == family)
  }
}

@Test @MainActor
func colorControlsUseTheSameDisplayP3BytesAsTheRenderer() {
  for (value, expected) in [(0xF74796, "#F74796"), (0x123456, "#123456"), (0, "#000000")] {
    let color = NSColor(terminalRGB: UInt32(value))
    #expect(color.colorSpace == .displayP3)
    #expect(color.terminalHex == expected)
  }
}

@Test @MainActor
func fileMenuCanRequestANewWindowWithoutAssigningAShortcut() throws {
  let app = NSApplication.shared
  try #require(app.windows.isEmpty)
  var count = 0
  let settings = WindowSettings(config: URL(filePath: "/dev/null"))
  let menu = terminalMenu(settings, newWindow: { count += 1 })
  let file = try #require(menu.item(withTitle: "File")?.submenu)
  let item = try #require(file.item(withTitle: "New Window"))
  #expect(item.keyEquivalent.isEmpty)
  file.performActionForItem(at: file.index(of: item))
  #expect(count == 1)
  #expect(file.item(withTitle: "Close Window")?.action == #selector(NSWindow.performClose(_:)))
  #expect(app.windows.isEmpty)
}

@Test @MainActor
func sessionCommandsUseTheWindowLuaBindingsWithoutReservingPrint() throws {
  let app = NSApplication.shared
  try #require(app.windows.isEmpty)
  let config = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: config) }
  for key in ["", "p", "k"] {
    if !key.isEmpty {
      try "bind('cmd+\(key)', 'terminal.session.show')".write(
        to: config, atomically: true, encoding: .utf8)
    }
    var actions: [TerminalSessionCommand] = []
    let menu = terminalMenu(WindowSettings(config: config), session: { actions.append($0) })
    let file = try #require(menu.item(withTitle: "File")?.submenu)
    let picker = try #require(file.item(withTitle: "Sessions…"))
    let hide = try #require(file.item(withTitle: "Move to Background"))
    #expect(picker.keyEquivalent == key)
    #expect(hide.keyEquivalent.isEmpty)
    file.performActionForItem(at: file.index(of: picker))
    file.performActionForItem(at: file.index(of: hide))
    #expect(actions == [.show, .background])
  }
  #expect(app.windows.isEmpty)
}
