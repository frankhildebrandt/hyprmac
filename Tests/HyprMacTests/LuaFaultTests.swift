import Foundation
import HyprConfig
import HyprIPC
import Testing

@testable import HyprMacKit

private func fault(_ source: String) throws -> String {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".lua")
  try source.write(to: file, atomically: true, encoding: .utf8)
  defer { try? FileManager.default.removeItem(at: file) }
  return try #require(#expect(throws: CommandError.self) { try Lua.read(file) }?.message)
}

@Test func aFaultyConfigurationNamesItsLineAndReason() throws {
  for (source, message) in [
    ("option('gap' 'x')", "1: ')' expected"),
    ("\noption('gap", "2: unfinished string"),
    ("\noptoin('gap', 8)", "2: attempt to call a nil value"),
    ("\nstring.rep({})", "2: bad argument #1"),
    ("run('x')", "1: Expected run in the function of an action"),
    ("return string.rep({})", " bad argument #1"),
    ("return string.format('%Z')", " Lua could not run this file"),
    ("\n\nworkspace('a', 3)", "3: Expected workspace options"),
    ("option('gap', 'a\\tb')", "1: Invalid control character"),
    ("\nwhile true do end", "2: Instruction budget exceeded"),
    ("action('a', 'x')\naction('a', 'x')", "2: Duplicate action name"),
    ("local function f() return f() + 1 end f()", " stack overflow"),
  ] {
    #expect(try fault(source) == "config.lua:" + message, "\(source)")
  }
}

/// Everybody can read the error, and a configuration can hold keys.
@Test func aFaultyConfigurationNeverRepeatsItsSource() throws {
  let secret = "AIzaSecret42"
  for source in [
    "option('gap' \(secret)", "x = = '\(secret)'", "\(secret)('x')", "x = \(secret).key",
    "goto \(secret)", "x = 42\(secret)", "option('gap', '\(secret)", "x = [[\n\(secret)",
    "x = '\(secret)' + 1", "x = '\(secret)' < 1", "local \(secret) = nil; \(secret)()",
    "local t = {['\(secret)']=string.rep}; t['\(secret)']({})", "string['\(secret)']()",
    "local t = {['a\\nconfig.lua:9: \(secret)']=workspace}; t['a\\nconfig.lua:9: \(secret)'](1)",
    "option('\(secret)\\n', 'x')", "workspace('a', {['\(secret)']='x'})",
    "action('\(secret)', function() end)", "action('\(secret)','x') action('\(secret)','x')",
  ] {
    let message = try fault(source)
    #expect(!message.contains(secret.dropLast(2)), "\(source)")
    #expect(message.hasPrefix("config.lua:"), "\(source)")
  }
}
