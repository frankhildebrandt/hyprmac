import AppKit
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor private func plan() throws -> [MenuSection] {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  return try MenuSection.all(#require(fixture.runtime.actions))
}

@MainActor @Test func theMenuFollowsTheThingsOnTheStage() throws {
  #expect(try plan().map(\.title) == ["HyprAvatar", "Stage", "Figure", "Voice", "Presentation"])
}

/// An entry that asks for a file has everything but its last value.
@MainActor @Test func everyMenuEntryIsAValidCommand() throws {
  let actions = try plan().flatMap(\.actions)
  for action in actions {
    if let panel = action.panel {
      #expect(AvatarCommand(rawValue: action.args[0]) != nil && action.args.count == 1)
      #expect(throws: Never.self) {
        try AvatarCommand.validated(action.args + [panel.value(URL(filePath: "/tmp/a.pdf"))])
      }
    } else {
      #expect(throws: Never.self) { try AvatarCommand.validated(action.args) }
    }
  }
}

private let root = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../..").standardized

private func translated() throws -> Set<String> {
  let file = root.appending(path: "Avatar/Localizable.xcstrings")
  let catalog = try Wire.decode(String(contentsOf: file, encoding: .utf8))
  return try Set(#require(catalog["strings"] as? Message).keys)
}

@MainActor @Test func everyMenuTitleIsTranslated() throws {
  let sections = try plan()
  let voices = sections.flatMap(\.actions).filter { $0.args[0] == AvatarCommand.setVoice.rawValue }
  let names = Set(["HyprAvatar", "Axo"] + voices.map(\.title))
  #expect(try Set(sections.flatMap(\.titles)).subtracting(names).subtracting(translated()) == [])
}

@Test func everyTextInTheCodeIsTranslated() throws {
  let folder = root.appending(path: "Sources/HyprAvatarApp")
  let files = try FileManager.default.subpathsOfDirectory(atPath: folder.path)
    .filter { $0.hasSuffix(".swift") }
  let texts = try files.flatMap { file in
    try String(contentsOf: folder.appending(path: file), encoding: .utf8).matches(
      of: /text\(\s*"([^"\\]+)"/
    )
    .map { String($0.1) }
  }
  #expect(texts.count > 30)
  #expect(try Set(texts).subtracting(translated()) == [])
}

/// No menu bar appears. The menus are only filled as if somebody had opened them.
@MainActor @Test func anOpenedMenuShowsTheStageOfThisMoment() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let menu = AvatarMenu(
    sections: { fixture.runtime.actions.map(MenuSection.all) ?? [] },
    send: { _ = try? fixture.runtime.execute($0) })
  let figure = try #require(menu.bar().items[2].submenu)
  func microphone() throws -> NSMenuItem {
    menu.menuNeedsUpdate(figure)
    return try #require(figure.item(withTitle: "Lips Follow the Microphone"))
  }
  let item = try microphone()
  #expect(item.state == .off && figure.item(withTitle: "Stop Speaking")?.isEnabled == false)
  _ = item.target?.perform(item.action, with: item)
  #expect(try microphone().state == .on)
}

@MainActor @Test func theStageMenuStartsAndEndsWatching() throws {
  let fixture = try RuntimeFixture(
    config: #"watch("tea", { github = { "octo/tea" } }) watch("cup", { github = { "octo/cup" } })"#)
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.watch", "tea"])
  let watches = try #require(fixture.runtime.actions).watches
  #expect(watches.map(\.title) == ["tea", "cup"] && watches.map(\.isOn) == [true, false])
  #expect(watches.map(\.args) == [["avatar.watch", "off"], ["avatar.watch", "cup"]])
}
