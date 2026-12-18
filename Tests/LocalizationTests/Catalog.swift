import Foundation
import Testing

let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent()

/// Compile the app catalog without building or launching a graphical application.
func withCatalog(_ app: String, check: (Bundle) throws -> Void) throws {
  let directory = FileManager.default.temporaryDirectory
    .appending(path: UUID().uuidString + ".bundle")
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: directory) }
  let info = try PropertyListEncoder().encode(["CFBundleDevelopmentRegion": "en"])
  try info.write(to: directory.appending(path: "Info.plist"))
  let compiler = Process()
  compiler.executableURL = URL(filePath: "/usr/bin/xcrun")
  compiler.arguments = [
    "xcstringstool", "compile", root.appending(path: app + "/Localizable.xcstrings").path,
    "-o", directory.path,
  ]
  try compiler.run()
  compiler.waitUntilExit()
  try #require(compiler.terminationStatus == 0)
  try check(#require(Bundle(url: directory)))
}
