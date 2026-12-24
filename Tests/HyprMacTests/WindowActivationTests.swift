import CoreGraphics
import Testing

@testable import HyprMacKit

private let area = CGRect(x: 0, y: 0, width: 1400, height: 1000)

struct WindowActivationTests {
  @Test func aWindowOnAnotherWorkspaceComesForwardWithItsWorkspace() throws {
    var desktop = Desktop()
    desktop.connect(["main": area])
    desktop.add("mail", on: "main")
    try desktop.execute(["workspace.focus", "code"])
    desktop.add("editor", on: "main")
    let reveals = try desktop.reveal("mail")
    #expect(reveals)
    #expect(desktop.name == "1")
    #expect(desktop.current.focus == "mail")
  }

  @Test func aWindowOfAHiddenAppIsSelectedBeforeTheAppReturns() throws {
    var desktop = Desktop()
    desktop.connect(["main": area])
    desktop.add("1-2-3", on: "main")
    desktop.add("4-5-6", on: "main")
    desktop.setHiddenApplications([1])
    let reveals = try desktop.reveal("1-2-3")
    #expect(reveals)
    #expect(desktop.current.focus == "1-2-3")
  }

  @Test func anotherMacOSDesktopOrAnUnmanagedWindowLeavesTheWorkspacesAlone() throws {
    var desktop = Desktop()
    desktop.connect(["main": area], native: ["main": "first"])
    desktop.add("away", on: "main")
    desktop.connect(["main": area], native: ["main": "second"])
    let name = desktop.name
    for id in ["away", "unknown"] {
      let reveals = try desktop.reveal(id)
      #expect(!reveals)
      #expect(desktop.name == name)
    }
  }
}
