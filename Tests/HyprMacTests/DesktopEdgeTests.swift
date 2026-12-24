import CoreGraphics
import Testing

@testable import HyprMacKit

@Test func desktopEdgeOnlyReservesEnoughRoomForIconsOnThePrimaryDisplay() {
  let main = CGRect(x: 0, y: 30, width: 3840, height: 1500)
  let icons = [3742.0, 3630, 4010, -200].map { CGRect(x: $0, y: 80, width: 64, height: 64) }
  var d = Desktop()
  d.connect([
    "main": main, "left": main.offsetBy(dx: -3840, dy: 0), "right": main.offsetBy(dx: 3840, dy: 0),
  ])
  for name in d.areas.keys { d.add(name, on: name) }
  let original = d.frames(gap: 8)
  d.revealDesktop(on: "main", icons: icons)
  var expected = original
  expected["main"]?.size.width -= 242
  #expect(d.frames(gap: 8) == expected)
  d.revealDesktop(on: nil, icons: [])
  #expect(d.frames(gap: 8) == original)
}

@Test func aDistantDesktopIconCannotOccupyMoreThanAThirdOfTheScreen() {
  let main = CGRect(x: 0, y: 30, width: 1202, height: 800)
  var d = Desktop()
  d.connect(["main": main])
  d.add("a", on: "main")
  d.revealDesktop(on: "main", icons: [CGRect(x: 100, y: 100, width: 64, height: 64)])
  #expect(d.frames(gap: 0)["a"]?.width == 802)
}

@Test func theDesktopShortcutCanBeReplacedInLua() throws {
  let defaults = try Settings.read(defaultConfigURL)
  let key = "cmd+ctrl+alt+right"
  #expect(defaults.bindings[key] == ["desktop.reveal", "toggle"])
  #expect(try Shortcut(key).key == 124)
  let custom = try Settings.load("bind('cmd+ctrl+option+left','desktop.reveal','toggle')")
  #expect(custom.bindings[key] == nil)
  #expect(try Shortcut("cmd+ctrl+option+left").key == 123)
  #expect(try Command.parse(["desktop.reveal", "on"]).tool == "desktop_reveal")
  #expect(try Command.parse(["desktop.reveal", "off"]).tool == "desktop_reveal")
  #expect(throws: CommandError.self) { try Command.parse(["desktop.reveal", "bad"]) }
}
