import Foundation
import TerminalWindow
import Testing

private let catalogURL = URL(filePath: #filePath).deletingLastPathComponent()
  .deletingLastPathComponent().deletingLastPathComponent().appending(
    path: "App/Localizable.xcstrings")

private let template = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../../../../Examples/terminal.lua").standardizedFileURL

@Test func eachTextShipsInAllFiveLanguages() throws {
  let data = try Data(contentsOf: catalogURL)
  let catalog = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
  let entries = try #require(catalog["strings"] as? [String: [String: Any]])
  #expect(catalog["sourceLanguage"] as? String == "en")
  for (key, entry) in entries {
    let translations = try #require(
      entry["localizations"] as? [String: [String: [String: String]]])
    #expect(Set(translations.keys) == ["en", "de", "fr", "es", "it"])
    for (code, translation) in translations {
      let value = try #require(translation["stringUnit"]?["value"])
      #expect(!value.isEmpty)
      if code == "en" { #expect(value == key) }
    }
  }
}

@Test(.enabled(if: luaIsInstalled))
func theLocalCloseKeyRequiresAnExplicitTerminalBinding() throws {
  let config = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: config) }
  #expect(WindowSettings(config: config).closeKey.isEmpty)
  for key in ["w", "k"] {
    try "bind('cmd+\(key)', 'app.close_terminal')".write(
      to: config, atomically: true, encoding: .utf8)
    #expect(WindowSettings(config: config).closeKey == key)
  }
  for invalid in [
    "bind('w', 'app.close_terminal')",
    "bind('cmd+w', 'app.close_terminal', 'force')",
    "bind('cmd+w', 'app.close_terminal')\nbind('cmd+t', 'app.close_terminal')",
    "bind('cmd+w', 'app.quit')",
    "bind('cmd+w', 'app.close_terminal')\noption('language', 'xx')",
  ] {
    try invalid.write(to: config, atomically: true, encoding: .utf8)
    #expect(WindowSettings(config: config).closeKey.isEmpty)
  }
}

@Test(.enabled(if: luaIsInstalled))
func theTerminalExampleBindsSessionsCloseCopyAndPaste() {
  let settings = WindowSettings(config: template)
  #expect(settings.closeKey == "w")
  #expect(settings.copyKey == "c")
  #expect(settings.pasteKey == "v")
  #expect(settings.sessionKey == "p")
  #expect(settings.backgroundKey.isEmpty)
  #expect(!settings.background(in: nil).drawsShader)
  #expect(settings.appearance.opacity == 1)
}

@Test(.enabled(if: luaIsInstalled))
func theOptionalCloudExampleKeepsTheCloseKey() throws {
  let config = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: config) }
  let source = try String(contentsOf: template, encoding: .utf8)
  let example = source.replacingOccurrences(
    of: #"-- option("background_"#, with: #"option("background_"#)
  try example.write(to: config, atomically: true, encoding: .utf8)
  let enabled = WindowSettings(config: config)
  #expect(enabled.appearance.shader == .hotPinkClouds)
  #expect(enabled.appearance.opacity == 0.8)
  #expect(enabled.appearance.shaderOpacity == 0.6)
  #expect(enabled.closeKey == "w")
  #expect(enabled.copyKey == "c")
  #expect(enabled.pasteKey == "v")
}

@Test(.enabled(if: luaIsInstalled))
func luaCanOverrideTheSystemLanguageButCannotSupplyArbitraryCommands() throws {
  let directory = FileManager.default.temporaryDirectory.appending(
    path: UUID().uuidString + ".bundle")
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: directory) }
  let info = try PropertyListEncoder().encode(["CFBundleDevelopmentRegion": "en"])
  try info.write(to: directory.appending(path: "Info.plist"))
  let compiler = Process()
  compiler.executableURL = URL(filePath: "/usr/bin/xcrun")
  compiler.arguments = ["xcstringstool", "compile", catalogURL.path, "-o", directory.path]
  try compiler.run()
  compiler.waitUntilExit()
  try #require(compiler.terminationStatus == 0)
  let bundle = try #require(Bundle(url: directory))
  let config = directory.appending(path: "config.lua")
  let fallback = bundle.localizedString(forKey: "End Session", value: "End Session", table: nil)
  #expect(WindowSettings(config: config, bundle: bundle).text("End Session") == fallback)
  for (code, expected) in [
    ("fr", "Terminer la session"), ("de", "Sitzung beenden"), ("es", "Finalizar sesión"),
    ("it", "Termina sessione"), ("en", "End Session"), ("nl", fallback),
  ] {
    try "local lang = '\(code)'\noption('language', lang)".write(
      to: config, atomically: true, encoding: .utf8)
    let text = WindowSettings(config: config, bundle: bundle).text
    #expect(text("End Session") == expected)
    #expect(text("Untranslated") == "Untranslated")
  }
  try "bind('cmd+w', 'app.close_terminal')\noption('language','fr')".write(
    to: config, atomically: true, encoding: .utf8)
  let settings = WindowSettings(config: config, bundle: bundle)
  #expect(settings.closeKey == "w")
  #expect(settings.text("End Session") == "Terminer la session")
  try "option('language','fr')\nbind('key','command')".write(
    to: config, atomically: true, encoding: .utf8)
  #expect(WindowSettings(config: config, bundle: bundle).text("End Session") == fallback)
}

@Test func everyTextInTheCodeAndEveryShaderNameIsTranslated() throws {
  let catalog = try #require(
    JSONSerialization.jsonObject(with: Data(contentsOf: catalogURL)) as? [String: Any])
  let entries = try #require(catalog["strings"] as? [String: Any])
  var keys = try textsInTheCode()

  for group in AppearanceChoices.shaders { keys.insert(group.title) }
  for shader in WindowSettings.BackgroundShader.allCases {
    keys.insert(shader.rawValue.replacingOccurrences(of: "-", with: " ").capitalized)
    for parameter in shader.parameters {
      keys.insert(parameter.name.replacingOccurrences(of: "_", with: " ").capitalized)
    }
  }
  #expect(keys.subtracting(entries.keys) == [])
}

/// `slider` and `color` translate their label in `Sources/TerminalWindow/Appearance`.
private func textsInTheCode() throws -> Set<String> {
  let package = catalogURL.deletingLastPathComponent().deletingLastPathComponent()
  let texts = try ["App", "Sources/TerminalWindow"].flatMap { folder in
    let files = try FileManager.default.subpathsOfDirectory(
      atPath: package.appending(path: folder).path)
    return try files.filter { $0.hasSuffix(".swift") }.flatMap { file in
      try String(contentsOf: package.appending(path: folder + "/" + file), encoding: .utf8)
        .matches(of: /(?:text|slider|color)\(\s*"([^"\\]+)"/).map { String($0.1) }
    }
  }
  #expect(texts.count > 60)
  return Set(texts)
}

extension ToolSettingsTests {
  @Test func theSampleToolBindingsCanBeEnabledTogetherWithCopyAndSessions() throws {
    let source = try String(contentsOf: template, encoding: .utf8)
    let marker = try #require(source.range(of: #"-- tool("stats","#))
    let enabled =
      String(source[..<marker.lowerBound])
      + source[marker.lowerBound...].replacingOccurrences(of: "-- ", with: "")
    let settings = try read(enabled)
    #expect(settings.tools.map(\.name) == ["stats", "keepr", "notes"])
    #expect(settings.tools.map(\.reuse) == [true, true, false])
    #expect(settings.copyKey == "c")
    #expect(settings.pasteKey == "v")
    #expect(settings.sessionKey == "p")
  }
}
