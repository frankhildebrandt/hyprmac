import Foundation
import Testing

private let project = URL(filePath: #filePath).deletingLastPathComponent()
  .deletingLastPathComponent().deletingLastPathComponent()

/// Sign a harmless copy ad hoc and let the release scripts inspect it.
private func inspect(entitlements: String) throws -> (status: Int32, output: String) {
  let process = Process()
  process.currentDirectoryURL = project.appending(path: "scripts/dmg")
  process.executableURL = URL(filePath: "/usr/bin/python3")
  process.arguments = [
    "-c",
    """
    import shutil, tempfile
    from pathlib import Path
    from signing import check_microphone, sign
    with tempfile.TemporaryDirectory() as folder:
        tool = Path(folder) / 'probe'
        shutil.copyfile('/usr/bin/true', tool)
        sign(tool, '-', 'org.example.probe', \(entitlements))
        check_microphone(tool)
    """,
  ]
  process.environment = ["PATH": "/usr/bin:/bin"]
  let pipe = Pipe()
  process.standardOutput = pipe
  process.standardError = pipe
  try process.run()
  let output = pipe.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  return (process.terminationStatus, String(decoding: output, as: UTF8.self))
}

@Test func hyprVoiceIsSignedWithTheMicrophoneEntitlement() throws {
  let result = try inspect(entitlements: "Path('../../Voice/HyprVoice.entitlements')")
  #expect(result.status == 0, "\(result.output)")
}

@Test func aSignatureWithoutTheMicrophoneEntitlementFailsVerification() throws {
  let result = try inspect(entitlements: "None")
  #expect(result.status != 0)
  #expect(result.output.contains("Missing microphone entitlement on probe"))
}
