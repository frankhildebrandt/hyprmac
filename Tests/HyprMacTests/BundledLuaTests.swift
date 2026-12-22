import Foundation
import HyprConfig
import Testing

@Test func aDistributedAppReadsItsConfigurationWithItsOwnInterpreter() throws {
  let app = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".app")
  let helpers = app.appending(path: "Contents/Helpers")
  try FileManager.default.createDirectory(at: helpers, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: app) }
  let config = app.appending(path: "config.lua")
  try "language\n".write(to: config, atomically: true, encoding: .utf8)
  let executable = helpers.appending(path: "luajit")
  try """
  #!/bin/sh
  test "$1" = -joff || exit 1
  read -r option
  printf 'option\\t%s\\tfr\\n' "$option"
  """.write(to: executable, atomically: true, encoding: .utf8)
  try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
  let rows = try LuaReader.read(config, declarations: "", app: app)
  #expect(rows == [["option", "language", "fr"]])
}
