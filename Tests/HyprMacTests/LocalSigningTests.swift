import Foundation
import Testing

private let script = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../scripts/sign-sparkle.sh").standardizedFileURL

/// Replace codesign with a recorder, so no test needs a certificate or the keychain.
private func signSparkle(identity: String, failing part: String = "none") throws
  -> (status: Int32, calls: [String])
{
  let files = FileManager.default
  let root = files.temporaryDirectory.appending(path: UUID().uuidString)
  try files.createDirectory(at: root, withIntermediateDirectories: false)
  defer { try? files.removeItem(at: root) }
  let log = root.appending(path: "log")
  let tool = root.appending(path: "codesign")
  try """
  #!/bin/bash
  echo "$*" >> "\(log.path)"
  [[ "$*" != *"\(part)" ]]
  """.write(to: tool, atomically: true, encoding: .utf8)
  try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
  let process = Process()
  process.executableURL = URL(filePath: "/bin/bash")
  process.arguments = [script.path, "Demo.app", identity]
  process.environment = ["PATH": root.path + ":/usr/bin:/bin"]
  try process.run()
  process.waitUntilExit()
  let calls = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
  return (process.terminationStatus, calls.split(separator: "\n").map(String.init))
}

@Test func sparkleIsSignedFromTheInsideOutWithTheIdentityOfTheApp() throws {
  let result = try signSparkle(identity: "Developer ID Application: Example (ABCDEFGHIJ)")
  #expect(result.status == 0)
  let framework = "Demo.app/Contents/Frameworks/Sparkle.framework"
  let parts = [
    "XPCServices/Downloader.xpc", "XPCServices/Installer.xpc", "Autoupdate", "Updater.app",
  ]
  try #require(result.calls.count == 5)
  for (call, path) in zip(
    result.calls, parts.map { framework + "/Versions/B/" + $0 } + [framework])
  {
    #expect(call.hasSuffix(" " + path))
    #expect(call.contains("--sign Developer ID Application: Example (ABCDEFGHIJ) "))
    #expect(call.contains("--options runtime"))
  }
}

@Test func aPartThatCannotBeSignedStopsTheBuild() throws {
  let result = try signSparkle(identity: "Example", failing: "Autoupdate")
  #expect(result.status != 0)
  #expect(result.calls.count == 3)
}
