import Foundation
import TerminalWindow
import Testing

private let catalogURL = URL(filePath: #filePath).deletingLastPathComponent()
  .deletingLastPathComponent().deletingLastPathComponent().appending(
    path: "App/Localizable.xcstrings")

@Test func eachMenuAndSessionWarningShipsInAllFiveLanguages() throws {
  let data = try Data(contentsOf: catalogURL)
  let catalog = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
  let entries = try #require(catalog["strings"] as? [String: [String: Any]])
  #expect(catalog["sourceLanguage"] as? String == "en")
  #expect(entries["End Session"] != nil)
  #expect(entries["Input buffer full. Some input may be missing."] != nil)
  #expect(
    entries[
      "Input and output have stopped. Keeping the window open preserves the last screen. Ending the session may stop programs and discard unsaved work."
    ] != nil)
  #expect(entries["Close Window"] != nil)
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

@Test(
  .enabled(if: FileManager.default.isExecutableFile(atPath: "/opt/homebrew/opt/luajit/bin/luajit")))
func luaCanOverrideTheSystemLanguageButCannotSupplyCommands() throws {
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
  #expect(WindowText(config: config, bundle: bundle)("End Session") == fallback)
  for (code, expected) in [
    ("fr", "Terminer la session"), ("de", "Sitzung beenden"), ("es", "Finalizar sesión"),
    ("it", "Termina sessione"), ("en", "End Session"), ("nl", fallback),
  ] {
    try "local lang = '\(code)'\noption('language', lang)".write(
      to: config, atomically: true, encoding: .utf8)
    let text = WindowText(config: config, bundle: bundle)
    #expect(text("End Session") == expected)
    #expect(text("Untranslated") == "Untranslated")
  }
  try "option('language','fr')\nbind('key','command')".write(
    to: config, atomically: true, encoding: .utf8)
  #expect(WindowText(config: config, bundle: bundle)("End Session") == fallback)
}
