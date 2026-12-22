import Foundation
import Testing

private let imagePath = ProcessInfo.processInfo.environment["HYPRMAC_TEST_DMG"]

/// Mount only an explicitly selected test image. Never open a Finder window or launch an app.
@Test(.enabled(if: imagePath != nil))
func theSuiteInstallsFourIndependentAppsWithTheirOwnLuaInterpreters() throws {
  let image = try #require(imagePath)
  let files = FileManager.default
  try #require(files.fileExists(atPath: image), "Build the disk image first")
  let mount = files.temporaryDirectory.appending(path: UUID().uuidString)
  try files.createDirectory(at: mount, withIntermediateDirectories: false)
  defer { _ = rmdir(mount.path) }

  func disk(_ args: String...) throws -> Bool {
    let process = try Process.run(URL(filePath: "/usr/bin/hdiutil"), arguments: args)
    process.waitUntilExit()
    return process.terminationStatus == 0
  }
  try #require(
    try disk(
      "attach", image, "-quiet", "-readonly", "-nobrowse", "-noautoopen",
      "-mountpoint", mount.path))
  defer {
    do { #expect(try disk("detach", "-quiet", mount.path)) } catch { Issue.record(error) }
  }
  let link = mount.appending(path: "Applications")
  #expect(try files.destinationOfSymbolicLink(atPath: link.path) == "/Applications")
  for (app, example) in [
    ("HyprMac", "config"), ("HyprBrowser", "browser"), ("HyprTerm", "terminal"),
    ("HyprVoice", "voice"),
  ] {
    let contents = mount.appending(path: "\(app).app/Contents")
    #expect(files.isExecutableFile(atPath: contents.appending(path: "MacOS/\(app)").path))
    #expect(files.fileExists(atPath: mount.appending(path: "Extras/\(example).lua").path))
    for locale in ["en", "de", "fr", "it", "es"] {
      let table = contents.appending(path: "Resources/\(locale).lproj/Localizable.strings")
      let translations = try PropertyListDecoder().decode(
        [String: String].self, from: Data(contentsOf: table))
      for key in ["Check for Updates…", "Check Daily for Updates"] {
        #expect(translations[key]?.isEmpty == false, "\(app) \(locale) \(key)")
      }
    }
    let sparkle = contents.appending(path: "Frameworks/Sparkle.framework/Versions/B")
    for path in ["Sparkle", "Autoupdate", "Updater.app/Contents/MacOS/Updater"] {
      #expect(files.isExecutableFile(atPath: sparkle.appending(path: path).path), "\(app) \(path)")
    }
    #expect(files.fileExists(atPath: contents.appending(path: "Resources/Sparkle.txt").path))
    let lua = contents.appending(path: "Helpers/luajit")
    try #require(files.isExecutableFile(atPath: lua.path))
    let process = Process()
    process.executableURL = lua
    process.environment = [:]
    process.arguments = ["-joff", "-e", "assert(_VERSION == 'Lua 5.1' and not jit.status())"]
    try process.run()
    process.waitUntilExit()
    #expect(process.terminationStatus == 0)
  }
  #expect(files.isExecutableFile(atPath: mount.appending(path: "Extras/hyprmacctl").path))
}
