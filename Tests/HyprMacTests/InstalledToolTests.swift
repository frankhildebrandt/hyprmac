import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test(arguments: [
  "HyprAvatar.app", "HyprAvatar.app/Contents/Info.plist",
  "HyprAvatar.app/Contents/MacOS/HyprAvatar", "HyprAvatar.app/Contents/Resources",
  "HyprAvatar.app/Contents/Resources/HyprTools.json",
])
func aSymlinkCannotSupplyAnInstallationOrItsTools(_ path: String) throws {
  let fixture = try ToolFixture()
  try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  let target = fixture.applications.appending(path: path)
  let moved = fixture.applications.appending(path: "elsewhere")
  let manager = FileManager.default
  try manager.moveItem(at: target, to: moved)
  try manager.createSymbolicLink(at: target, withDestinationURL: moved)
  #expect(ToolDiscovery(session: fixture.session).commands().isEmpty)
  try manager.removeItem(at: moved)
  #expect(ToolDiscovery(session: fixture.session).commands().isEmpty)
}

@Test func onlyCompleteKnownApplicationsQualifyForTheLegacyFallback() throws {
  let fixture = try ToolFixture()
  try fixture.install(.voice, catalog: ToolApp.voice.catalog(), identifier: "other.bundle")
  let browser = try fixture.install(.browser, catalog: ToolApp.browser.catalog())
  try FileManager.default.removeItem(at: browser.appending(path: "MacOS/HyprBrowser"))
  try fixture.install(.desktop, catalog: Data("broken".utf8))
  try fixture.install(.terminal, catalog: sampleCatalog([], app: .terminal))
  try fixture.install(.avatar)
  let commands = ToolDiscovery(session: fixture.session).commands()
  #expect(commands.count == ToolApp.avatar.actions.count)
  #expect(commands.allSatisfy { $0.name.hasPrefix("avatar.") })
}

@Test func anInstalledCatalogReplacesExactlyOneAppWhileOthersStayAbsent() throws {
  let fixture = try ToolFixture()
  let discovery = ToolDiscovery(session: fixture.session)
  #expect(discovery.commands().isEmpty)
  let contents = try fixture.install(.avatar, catalog: sampleCatalog([sampleTool()]))
  #expect(discovery.commands().map(\.name) == ["avatar.light.fade"])
  try FileManager.default.removeItem(at: contents.deletingLastPathComponent())
  #expect(discovery.commands().isEmpty)
}
