import Foundation
import Testing

private func runDistribution(
  _ arguments: [String], identity: String, in root: URL = project
) throws -> (status: Int32, output: String) {
  let result = try run(
    "/usr/bin/python3", ["scripts/dmg"] + arguments, in: root,
    environment: ["PATH": "/usr/bin:/bin", "HYPRMAC_SIGN_IDENTITY": identity],
    capturesErrors: true)
  return (result.status, String(decoding: result.output, as: UTF8.self))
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
  try #require(try run("/usr/bin/git", ["init", "-q", root.path]).status == 0)
  try files.copyItem(
    at: project.appending(path: "scripts/dmg"), to: root.appending(path: "scripts/dmg"))
  let result = try runDistribution(
    ["--release", "test-profile"], identity: "Developer ID Application: Example (ABCDEFGHIJ)",
    in: root)
  #expect(result.status != 0)
  #expect(result.output.contains("clean Git checkout"))
}
