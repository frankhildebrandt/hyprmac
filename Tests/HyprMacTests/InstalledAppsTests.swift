import Foundation
import Testing

@testable import HyprMacKit

private func addApp(_ path: String, id: String?, to root: URL) throws {
  let contents = root.appending(path: path + "/Contents")
  try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
  var info = ["CFBundlePackageType": "APPL"]
  info["CFBundleIdentifier"] = id
  try PropertyListEncoder().encode(info).write(to: contents.appending(path: "Info.plist"))
}

@Test func installedAppsIncludeFoldersOnceAndInAlphabeticalOrder() throws {
  let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  try addApp("First/Zed.app", id: "test.zed", to: root)
  try addApp("First/Tools/Atlas.app", id: "test.atlas", to: root)
  try addApp("First/Atlas.app/Contents/Helper.app", id: "test.helper", to: root)
  try addApp("First/Nameless.app", id: nil, to: root)
  try addApp("Second/Zed Copy.app", id: "test.zed", to: root)
  let apps = LauncherEntry.apps(
    in: ["First", "Second", "Missing"].map { root.appending(path: $0) })
  #expect(apps.map(\.title) == ["Atlas", "Zed"])
  #expect(apps.map(\.steps) == [[["app.open", "test.atlas"]], [["app.open", "test.zed"]]])
  #expect(apps.map(\.bundle) == ["test.atlas", "test.zed"])
  #expect(apps.map(\.alias) == ["Atlas", "Zed"])
}

@Test func aHiddenLinkCountsBecauseMacOSShipsSafariThatWay() throws {
  let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  try addApp("System/Browser.app", id: "test.browser", to: root)
  try FileManager.default.createDirectory(
    at: root.appending(path: "Apps"), withIntermediateDirectories: false)
  var link = root.appending(path: "Apps/Browser.app")
  try FileManager.default.createSymbolicLink(
    at: link, withDestinationURL: root.appending(path: "System/Browser.app"))
  var hidden = URLResourceValues()
  hidden.isHidden = true
  try link.setResourceValues(hidden)
  #expect(LauncherEntry.apps(in: [root.appending(path: "Apps")]).map(\.title) == ["Browser"])
}

@Test func openingAnAppNeedsAnExactBundleID() throws {
  #expect(try Command.parse(["app.open", "com.apple.mail"]).tool == "app_open")
  #expect(throws: CommandError.self) { try Command.parse(["app.open", "../Mail.app"]) }
}
