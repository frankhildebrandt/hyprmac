import Foundation
import HyprIPC
import TerminalWindow
import Testing

@MainActor private func preferencesTest(_ body: (UserDefaults) throws -> Void) throws {
  let name = "HyprTerm.test." + UUID().uuidString
  let defaults = try #require(UserDefaults(suiteName: name))
  defer { defaults.removePersistentDomain(forName: name) }
  try body(defaults)
}

@Test @MainActor
func aFontChangeStaysInThisWindowUntilExplicitlySavedForFutureWindows() throws {
  try preferencesTest { defaults in
    let lua = TerminalAppearance()
    @MainActor func newWindow() -> AppearancePreferences {
      AppearancePreferences(launch: lua, defaults: defaults)
    }
    let first = newWindow()
    let second = newWindow()
    var updates: [TerminalAppearance] = []
    first.changed = { updates.append($0) }
    try first.set(.size, to: "21")
    #expect(updates.map(\.fontSize) == [21])
    #expect(second.value == lua)
    #expect(newWindow().value == lua)
    first.save()
    #expect(newWindow().value.fontSize == 21)
    #expect(second.value == lua)
    try first.set(.size, to: "13")
    #expect(newWindow().value.fontSize == 21)
    #expect(updates.map(\.fontSize) == [21, 13])
  }
}

@Test @MainActor
func resettingToLuaIsLocalAndSavingItReleasesOnlyTheAppearanceOverrides() throws {
  try preferencesTest { defaults in
    defaults.set("keep", forKey: "unrelated")
    var lua = TerminalAppearance()
    try lua.set(.opacity, to: "0.8")
    try lua.set(.shader, to: "hot-pink-clouds")
    try lua.set(.shaderOpacity, to: "0.6")
    let first = AppearancePreferences(launch: lua, defaults: defaults)
    try first.set(.foreground, to: "#FCBA7D")
    try first.set(.shader, to: "water")
    first.save()
    #expect(first.saved)
    first.reset()
    #expect(!first.saved)
    #expect(first.value == lua)
    try lua.set(.opacity, to: "0.36")
    let second = AppearancePreferences(launch: lua, defaults: defaults)
    #expect(second.value.shader == .water)
    #expect(second.value.opacity == 0.36)
    #expect(second.value.foregroundColor == 0xFCBA7D)
    first.restore()
    #expect(first.value.shader == .water)
    #expect(first.value.opacity == 0.8)
    first.reset()
    first.save()
    #expect(AppearancePreferences(launch: lua, defaults: defaults).value == lua)
    #expect(second.value.shader == .water)
    #expect(defaults.string(forKey: "unrelated") == "keep")
  }
}

@Test @MainActor
func externalViewActionsUseTheSameWindowAndNeverPersistAnInvalidValue() throws {
  try preferencesTest { defaults in
    let lua = TerminalAppearance()
    let panel = AppearancePreferences(launch: lua, defaults: defaults)
    var opened: [AppearanceSection] = []
    @MainActor func send(_ command: TerminalViewCommand) throws {
      try panel.perform(command) { opened.append($0) }
    }
    try send(.open(.colors))
    try send(.set(.background, "#201743"))
    #expect(panel.value.backgroundColor == 0x201743)
    #expect(throws: CommandError.self) { try send(.set(.shader, "not-a-shader")) }
    try send(.save)
    try send(.reset)
    #expect(panel.value == lua)
    try send(.restore)
    #expect(panel.value.backgroundColor == 0x201743)
    #expect(panel.value.shader == .none)
    #expect(opened == [.colors])
  }
}

extension BackgroundSettingsTests {
  @Test @MainActor
  func shaderAdjustmentsAreScopedToTheEffectAndStillAllowProjectOverrides() throws {
    let source = try settings(
      """
      option("background_shader", "hot-pink-clouds")
      shader("hot-pink-clouds", { speed = 0.6, glow = 1.7 })
      """)
    try preferencesTest { defaults in
      let panel = AppearancePreferences(launch: source.appearance, defaults: defaults)
      @MainActor func current() -> ShaderStyle {
        source.applying(panel.value).background(in: nil).shaderStyle
      }
      @MainActor func tune(_ name: String, _ amount: Double) throws {
        try panel.perform(.shader("hot-pink-clouds", name, amount)) { _ in
          Issue.record("Tuning a shader must not open a window")
        }
      }
      try tune("glow", 0.9)
      #expect(current().settings["speed"] == 0.6)
      #expect(current().settings["glow"] == 0.9)
      #expect(throws: CommandError.self) { try tune("glow", 4) }
      #expect(throws: CommandError.self) { try tune("wave_height", 0.2) }
      try panel.set(.shader, to: "blue-clouds")
      #expect(current().settings["glow"] == 1)
      panel.save()
      let next = AppearancePreferences(launch: source.appearance, defaults: defaults)
      try next.set(.shader, to: "hot-pink-clouds")
      let restored = source.applying(next.value)
      #expect(restored.background(in: nil).shaderStyle.settings["glow"] == 0.9)
      let path = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
      try FileManager.default.createDirectory(at: path, withIntermediateDirectories: false)
      defer { try? FileManager.default.removeItem(at: path) }
      try "shader('hot-pink-clouds', {glow = 1.5})".write(
        to: path.appending(path: ".hyprterm.lua"), atomically: true, encoding: .utf8)
      let project = restored.background(in: path).shaderStyle
      #expect(project.settings["glow"] == 1.5)
      #expect(project.settings["speed"] == 0.6)
    }
  }
}

@Test @MainActor
func randomPreviewFollowsTheWindowsActualChoiceButSavesRandom() throws {
  try preferencesTest { defaults in
    let lua = TerminalAppearance()
    let panel = AppearancePreferences(launch: lua, defaults: defaults)
    try panel.set(.shader, to: "random")
    panel.resolvedShader = .glyphRain
    #expect(panel.preview.shader == .glyphRain)
    panel.resolvedShader = .water
    #expect(panel.preview.shader == .water)
    panel.save()
    #expect(AppearancePreferences(launch: lua, defaults: defaults).value.shader == .random)
    try panel.set(.shader, to: "aurora")
    #expect(panel.preview.shader == .aurora)
  }
}

@Test @MainActor
func returningAControlToItsLuaValueDoesNotFreezeThatSettingForNewWindows() throws {
  try preferencesTest { defaults in
    var lua = TerminalAppearance()
    try lua.set(.opacity, to: "0.8")
    let panel = AppearancePreferences(launch: lua, defaults: defaults)
    try panel.set(.size, to: "20")
    try panel.set(.opacity, to: "0.35")
    try panel.set(.opacity, to: "0.80")
    panel.save()

    try lua.set(.opacity, to: "0.92")
    let next = AppearancePreferences(launch: lua, defaults: defaults)
    #expect(next.value.opacity == 0.92)
    #expect(next.value.fontSize == 20)
  }
}

extension BackgroundSettingsTests {
  @Test @MainActor
  func shaderKnobsReturnedToTheirInheritedValuesFollowLaterLuaChanges() throws {
    let source = try settings(
      """
      option("background_shader", "hot-pink-clouds")
      shader("hot-pink-clouds", { speed = 0.6 })
      """)
    let later = try settings(
      """
      option("background_shader", "hot-pink-clouds")
      shader("hot-pink-clouds", { speed = 0.9, glow = 1.4 })
      """)
    try preferencesTest { defaults in
      let panel = AppearancePreferences(launch: source.appearance, defaults: defaults)
      for (key, value) in [("speed", 0.2), ("glow", 0.7), ("speed", 0.6), ("glow", 1.0)] {
        try panel.perform(.shader("hot-pink-clouds", key, value)) { _ in }
      }
      panel.save()
      let next = AppearancePreferences(launch: later.appearance, defaults: defaults)
      #expect(later.applying(next.value).background(in: nil) == later.background(in: nil))
    }
  }
}
