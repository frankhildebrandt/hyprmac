import Foundation
import Testing

private let package = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../..").standardizedFileURL

/// The files stand in for the real build, which downloads a compiler and takes minutes.
private struct Bridge {
  let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

  init() throws {
    for file in [
      "GhosttyVT/prepare.sh", "GhosttyVT/.build/vt/include/ghostty/vt.h",
      "GhosttyMetal/prepare.sh", "GhosttyMetal/notices.py", "GhosttyMetal/Native/offscreen.patch",
      "GhosttyMetal/Native/hypr_metal.zig", "GhosttyMetal/.build/native/ThirdParty.txt",
      "GhosttyMetal/.build/native/lib/libhypr-metal.a",
    ] { try write("original", to: file) }
    try FileManager.default.copyItem(
      at: package.appending(path: "stamp.sh"), to: root.appending(path: "GhosttyMetal/stamp.sh"))
  }

  func write(_ text: String, to file: String) throws {
    let url = root.appending(path: file)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try text.write(to: url, atomically: true, encoding: .utf8)
  }

  func stamp(_ arguments: String...) throws -> Bool {
    let process = Process()
    process.executableURL = URL(filePath: "/bin/bash")
    process.arguments = [root.appending(path: "GhosttyMetal/stamp.sh").path] + arguments
    try process.run()
    process.waitUntilExit()
    return process.terminationStatus == 0
  }
}

@Test(arguments: [
  "GhosttyVT/prepare.sh", "GhosttyMetal/prepare.sh", "GhosttyMetal/Native/offscreen.patch",
  "GhosttyMetal/Native/hypr_metal.zig", "GhosttyMetal/.build/native/lib/libhypr-metal.a",
])
func aBridgeIsCurrentOnlyWhileItsSourcesAndProductsStayTheSame(_ file: String) throws {
  let bridge = try Bridge()
  defer { try? FileManager.default.removeItem(at: bridge.root) }
  #expect(try !bridge.stamp("--check"))
  try #require(try bridge.stamp())
  #expect(try bridge.stamp("--check"))
  try bridge.write("changed", to: file)
  #expect(try !bridge.stamp("--check"))
  try bridge.write("original", to: file)
  #expect(try bridge.stamp("--check"))
  try FileManager.default.removeItem(at: bridge.root.appending(path: file))
  #expect(try !bridge.stamp("--check"))
}
