import Foundation
import Testing

private let project = URL(filePath: #filePath).deletingLastPathComponent()
  .deletingLastPathComponent().deletingLastPathComponent()

private func runDistribution(
  _ arguments: [String], identity: String, in root: URL = project
) throws -> (status: Int32, output: String) {
  let process = Process()
  process.currentDirectoryURL = root
  process.executableURL = URL(filePath: "/usr/bin/python3")
  process.arguments = ["scripts/dmg"] + arguments
  process.environment = ["PATH": "/usr/bin:/bin", "HYPRMAC_SIGN_IDENTITY": identity]
  let pipe = Pipe()
  process.standardOutput = pipe
  process.standardError = pipe
  try process.run()
  let result = pipe.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  return (process.terminationStatus, String(decoding: result, as: UTF8.self))
}

@Test func aPublicDiskImageCannotBeSignedAdHoc() throws {
  let result = try runDistribution(["--release", "test-profile"], identity: "-")
  #expect(result.status != 0)
  #expect(result.output.contains("Developer ID Application"))
}

@Test func aDevelopmentIdentityIsRefusedBeforeBuildingForDistribution() throws {
  let result = try runDistribution(
    ["--release", "test-profile"], identity: "Apple Development: Demo")
  #expect(result.status != 0)
  #expect(result.output.contains("Developer ID Application"))
}

@Test func anEmptyKeychainProfileNeverFallsBackToALocalImage() throws {
  let result = try runDistribution(
    ["--release", "  "], identity: "Developer ID Application: Example (ABCDEFGHIJ)")
  #expect(result.status != 0)
  #expect(result.output.contains("Keychain profile"))
}

@Test func anUnsignedFileFailsReleaseVerificationBeforeMounting() throws {
  let image = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".dmg")
  try Data("Unsigned".utf8).write(to: image)
  defer { try? FileManager.default.removeItem(at: image) }
  let result = try runDistribution(["--verify", image.path], identity: "-")
  #expect(result.status != 0)
  #expect(result.output.contains("Missing Developer ID signature"))
}

@Test func aReleaseRefusesToLeaveLocalSourceChangesOutOfTheDiskImage() throws {
  let files = FileManager.default
  let root = files.temporaryDirectory.appending(path: UUID().uuidString)
  try files.createDirectory(at: root.appending(path: "scripts"), withIntermediateDirectories: true)
  defer { try? files.removeItem(at: root) }
  let git = try Process.run(URL(filePath: "/usr/bin/git"), arguments: ["init", "-q", root.path])
  git.waitUntilExit()
  try #require(git.terminationStatus == 0)
  try files.copyItem(
    at: project.appending(path: "scripts/dmg"), to: root.appending(path: "scripts/dmg"))
  let result = try runDistribution(
    ["--release", "test-profile"], identity: "Developer ID Application: Example (ABCDEFGHIJ)",
    in: root)
  #expect(result.status != 0)
  #expect(result.output.contains("clean Git checkout"))
}
