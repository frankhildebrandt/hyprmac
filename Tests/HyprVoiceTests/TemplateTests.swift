import Foundation
import HyprVoice
import Testing

@Test @MainActor func aTemplateThatCannotBeWrittenIsNotReportedAsAFaultyLuaFile() throws {
  let files = FileManager.default
  let directory = files.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? files.removeItem(at: directory) }
  let resources = directory.appending(path: "Template.bundle")
  try files.createDirectory(at: resources, withIntermediateDirectories: true)
  try "bind('rightalt','voice.hold')".write(
    to: resources.appending(path: "voice.lua"), atomically: true, encoding: .utf8)
  let config = directory.appending(path: "config.lua")
  try files.createSymbolicLink(
    at: config, withDestinationURL: directory.appending(path: "missing/config.lua"))
  let setup = VoiceSetup(
    bundle: try #require(Bundle(url: resources)),
    dictionaryFile: directory.appending(path: "dictionary.json"), config: config)
  setup.configure()
  #expect(setup.faultyPage == nil)
  let notice = try #require(setup.installNotice)
  #expect(notice.hasPrefix("Could not create ~/.config/hyprvoice/config.lua."))
  try files.removeItem(at: config)
  setup.configure()
  #expect(setup.installNotice == nil)
  #expect(try VoiceSettings.read(config).holdKey == "rightalt")
}
