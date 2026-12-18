import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

@Test @MainActor func theBlockedNavigationHintNamesTheOwnerAndOffersOnlyTheSavedStart() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  try session.createWorkspace("Arbeit")
  try session.createWorkspace("Privat")
  try session.switchWorkspace("Arbeit", in: window)
  let pin = try session.open("work.example/home?secret=value", in: window)
  try session.pin(pin, in: window, scope: .window)
  try session.switchWorkspace("Privat", in: window)
  try session.select(pin, in: window)
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(window), settings: BrowserSettings(), profiles: session.workspaces
  ) { calls.append($0) }
  let message = try #require(scene.pinNavigationHint)
  #expect(message.contains("Arbeit"))
  #expect(!message.contains("secret"))
  #expect(!message.contains("Privat"))
  scene.openPinStart()
  #expect(calls == [["browser.tab.open_start", window.uuidString, pin.uuidString]])
}
