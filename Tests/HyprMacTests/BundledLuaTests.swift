import Foundation
import HyprConfig
import HyprIPC
import Testing

/// Reads a configuration with a script in place of the bundled interpreter.
private func read(interpreter script: String) throws -> [[String]] {
  let app = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".app")
  let helpers = app.appending(path: "Contents/Helpers")
  try FileManager.default.createDirectory(at: helpers, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: app) }
  let config = app.appending(path: "config.lua")
  try "language\n".write(to: config, atomically: true, encoding: .utf8)
  let executable = helpers.appending(path: "luajit")
  try ("#!/bin/sh\n" + script).write(to: executable, atomically: true, encoding: .utf8)
  try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
  return try LuaReader.declarations(in: config, program: "", app: app).map(\.fields)
}

@Test func aDistributedAppReadsItsConfigurationWithItsOwnInterpreter() throws {
  let rows = try read(
    interpreter: """
      test "$1" = -joff || exit 1
      read -r option
      printf '1\\toption\\t%s\\tfr\\n' "$option"
      """)
  #expect(rows == [["option", "language", "fr"]])
}

/// An empty message would look like a configuration without errors.
@Test(arguments: [
  ("exec /bin/sleep 20", "Lua configuration timed out"),
  ("exit 3", "Lua interpreter failed"),
  ("kill -SEGV $$", "Lua interpreter failed"),
  ("echo 'luajit: broken'; exit 1", "Lua interpreter failed"),
  ("printf 'fault\\t2\\tExpected a list'; exit 1", "config.lua:2: Expected a list"),
])
func aFailedReadAlwaysNamesAReason(_ script: String, _ message: String) throws {
  let error = #expect(throws: CommandError.self) { try read(interpreter: script) }
  #expect(error?.message == message)
}
