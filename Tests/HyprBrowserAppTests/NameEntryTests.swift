import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

@Test @MainActor func theWindowNameEditorUsesTheOriginalWindowIDAndTrimsWhitespace() throws {
  var session = BrowserSession()
  let id = try session.activate("Work")
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(),
    profiles: session.workspaces
  ) { calls.append($0) }
  scene.beginNaming(.window)
  #expect(scene.nameEntry?.value == "Work")
  scene.nameEntry?.value = "  Project notes  "
  scene.submitName()
  #expect(calls == [["browser.window.rename", id.uuidString, "Project notes"]])
  #expect(scene.nameEntry == nil)
}

@Test @MainActor func creatingAWorkspaceFromTheProfilePickerDoesNotMoveTheCurrentTabs() throws {
  var session = BrowserSession()
  let id = try session.activate("Work")
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(),
    profiles: session.workspaces
  ) { calls.append($0) }
  scene.beginNaming(.workspace)
  #expect(scene.nameEntry?.value == "")
  scene.nameEntry?.value = "Research"
  scene.submitName()
  #expect(calls == [["browser.workspace.create", "Research"]])
  #expect(scene.nameEntry == nil)
}

@Test @MainActor func anInvalidBrowserNameStaysEditableAndIsNeverSubmitted() throws {
  var session = BrowserSession()
  let id = session.newWindow()
  var calls: [[String]] = []
  let scene = BrowserScene(
    window: try session.window(id), settings: BrowserSettings(),
    profiles: session.workspaces
  ) { calls.append($0) }
  scene.beginNaming(.workspace)
  for input in ["  ", "current", UUID().uuidString, "default"] {
    scene.nameEntry?.value = input
    scene.submitName()
    #expect(scene.nameEntry?.value == input)
    #expect(calls.isEmpty)
  }
}
