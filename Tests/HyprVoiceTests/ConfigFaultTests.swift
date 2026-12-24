import Foundation
import HyprIPC
import HyprVoice
import Testing

/// Lua runs in its own process. Waiting for many of them must not block the main actor.
private func fault(_ source: String) throws -> String {
  try #require(#expect(throws: CommandError.self) { try config(source) }?.message)
}

@MainActor private func loadFault(
  _ source: String, register: ([String: [String]]) throws -> Void
) throws -> String {
  let dictionary = temporaryDictionary()
  let directory = dictionary.deletingLastPathComponent()
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: directory) }
  let lua = directory.appending(path: "config.lua")
  try source.write(to: lua, atomically: true, encoding: .utf8)
  let setup = VoiceSetup(dictionaryFile: dictionary)
  let error = #expect(throws: CommandError.self) {
    try setup.loadConfiguration(lua, register: register)
  }
  let message = try #require(error?.message)
  #expect(setup.faultyPage == .general)
  #expect(setup.configNotice == "Invalid configuration · " + message)
  return message
}

@Test func aFaultyConfigurationNamesItsLineAndReason() throws {
  for (source, message) in [
    ("option('locale','de-DE')\noption('modell','apple')", "2: Unknown voice option"),
    ("\noption('language','xx')", "2: Invalid language (expected de, en, fr, es or it)"),
    ("app('mail',{\n  model='nothing'})", "1: Unknown model"),
    ("\nreplace('com.example.*','a','b')", "2: Expected * or an exact app bundle ID in replace"),
    ("bind('rightalt','voice.hold')\nbind('x','voice.cancel')", "2: Invalid shortcut"),
    ("\nword('*',' Name')", "2: Invalid dictionary entry"),
    ("\n\nword('*', 3)", "3: Invalid declaration"),
    ("option('locale' 'de')", "1: ')' expected"),
    ("\noption('locale", "2: unfinished string"),
    ("\noptoin('locale','de')", "2: attempt to call a nil value"),
    ("option('newline','a\\tb')", "1: Invalid control character"),
    ("word('*','Name')\n\nword('*','name')", "3: Conflicting dictionary entries"),
  ] {
    #expect(try fault(source) == "config.lua:" + message)
  }
}

@Test(arguments: ["{'a', 2}", "{'a', nil, 'b'}", "{x = 'a'}", "{[1.5] = 'a'}", "'a'"])
func theVariantsOfAWordMustBeADenseListOfTexts(_ variants: String) {
  #expect(throws: CommandError.self) { try config("word('*', 'Name', \(variants))") }
}

@Test func aFaultyConfigurationNeverRepeatsItsSource() throws {
  let secret = "AIzaSecret42"
  for source in [
    "option('locale' \(secret)", "x = = '\(secret)'", "\(secret)('x')", "x = \(secret).key",
    "goto \(secret)", "x = 42\(secret)", "option('\(secret)','x')", "option('locale','\(secret)')",
    "option('language','\(secret)')", "option('whisper_model','\(secret)')",
    "bind('\(secret)','voice.hold')", "bind('ctrl+x','\(secret)')", "app('\(secret)',{x='y'})",
    "app('mail',{\(secret)='y'})", "app('mail',{model='\(secret)'})",
    "replace('\(secret) ','a','b')", "word('*','\(secret) ')", "('\(secret)'):rep({})",
    "word('*','\(secret)') word('*','\(secret)')", "x = '\(secret)' + 1", "x = '\(secret)' < 1",
    "local \(secret) = nil; \(secret)()", "x = [[\n\(secret)", "option('\(secret)\\n','x')",
  ] {
    #expect(try !fault(source).contains(secret.dropLast(2)), "\(source)")
  }
}

/// A traceback names functions after the keys of their tables, even across lines.
@Test func namesInATracebackNeverBecomeTheLineOrTheReason() throws {
  for (key, call) in [
    ("config.lua:987654:", "app, 3"), ("config.lua:987654:", "word, '*', 3"),
    ("a\\n\\tconfig.lua:987654: in ", "app, 3"), ("malformed number", "app, 3"),
    ("config.lua:987654:", "option, 'locale', 'a\\tb'"),
  ] {
    let parts = call.split(separator: ", ", maxSplits: 1)
    let message = try fault("local t = {['\(key)']=\(parts[0])}\nt['\(key)'](\(parts[1]))")
    let reason =
      parts[0] == "option" ? "Invalid control character" : "Invalid declaration"
    #expect(message == "config.lua:2: " + reason, "\(key) \(call)")
  }
}

@Test @MainActor func anUnavailableShortcutIsNamedByItsLineOnly() throws {
  let message = try loadFault("bind('rightalt','voice.hold')\nbind('ctrl+alt+x','voice.cancel')") {
    throw CommandError("Shortcut unavailable: " + ($0.keys.first ?? ""))
  }
  #expect(message == "config.lua:2: Shortcut unavailable")
}

@Test @MainActor func aRepairedConfigurationClearsTheNotice() throws {
  let dictionary = temporaryDictionary()
  let directory = dictionary.deletingLastPathComponent()
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: directory) }
  let lua = directory.appending(path: "config.lua")
  let setup = VoiceSetup(dictionaryFile: dictionary)
  try "option(".write(to: lua, atomically: true, encoding: .utf8)
  #expect(throws: CommandError.self) { try setup.loadConfiguration(lua) }
  #expect(setup.configNotice == "Invalid configuration · config.lua:1: unexpected symbol")
  try "option('locale','de-DE')".write(to: lua, atomically: true, encoding: .utf8)
  try setup.loadConfiguration(lua)
  #expect(setup.configNotice == nil)
}

@Test func lineNumbersDoNotShrinkTheRoomForDeclarations() throws {
  let name = String(repeating: "a", count: 40)
  let source = (0..<1000).map { "word('*','\(name)\($0)')" }.joined(separator: "\n")
  #expect(try config(source).profile(for: "any").dictionaryWords.count == 1000)
}

@Test func aConfigurationThatRunsTooLongIsNamedAsSuch() throws {
  let endless = "local x = ('a'):rep(40):find(('a*'):rep(30) .. 'b')"
  #expect(try fault(endless) == "Lua configuration timed out")
}
