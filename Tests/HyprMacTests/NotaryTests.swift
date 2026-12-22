import Foundation
import Testing

/// A stub client can report rejection in JSON despite returning a successful process status.
@Test func aRejectedSubmissionCannotReachStapler() throws {
  let files = FileManager.default
  let root = files.temporaryDirectory.appending(path: UUID().uuidString)
  try files.createDirectory(at: root, withIntermediateDirectories: true)
  defer { try? files.removeItem(at: root) }
  let xcrun = root.appending(path: "xcrun")
  try """
  #!/bin/sh
  echo "$1 $2" >> calls
  case "$1 $2" in
    "notarytool submit") echo '{"id":"1acb4943-f1d7-420c-94c5-a86e8b3c10d1"}' ;;
    "notarytool wait") echo '{"id":"1acb4943-f1d7-420c-94c5-a86e8b3c10d1","status":"Invalid"}' ;;
    *) exit 91 ;;
  esac
  """.write(to: xcrun, atomically: true, encoding: .utf8)
  try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: xcrun.path)
  let scripts = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appending(path: "scripts/dmg")
  let process = Process()
  process.executableURL = URL(filePath: "/usr/bin/python3")
  process.currentDirectoryURL = root
  process.environment = ["PATH": root.path, "PYTHONPATH": scripts.path]
  process.arguments = ["-c", "from notary import notarize; notarize('example.dmg', 'Test')"]
  process.standardError = FileHandle.nullDevice
  try process.run()
  process.waitUntilExit()
  #expect(process.terminationStatus == 1)
  let calls = try String(contentsOf: root.appending(path: "calls"), encoding: .utf8)
  #expect(calls == "notarytool submit\nnotarytool wait\n")
}
