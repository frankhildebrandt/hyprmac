import Foundation
import HyprBrowserKit
import HyprIPC
import Testing

@Test func sqliteRestoresAWindowPinAlongsideEachProfilesOwnSelection() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let (docs, pin, personal) = try store.update { session in
      let docs = try session.activate("Docs")
      let pin = try session.open("swift.org", in: docs)
      try session.pin(pin, in: docs, scope: .window)
      try session.createWorkspace("private")
      try session.switchWorkspace("private", in: docs)
      let personal = try session.open("example.com", in: docs)
      try session.select(pin, in: docs)
      try session.close(docs)
      return (docs, pin, personal)
    }
    let restored = try BrowserStore(file: file)
    #expect(restored.session == store.session)
    try restored.update { session in
      try session.activate("Docs")
      #expect(try session.window(docs).selection == pin)
      try session.pin(pin, in: docs, scope: .workspace)
      #expect(try session.window(docs).selection == personal)
    }
    #expect(try BrowserStore(file: file).session == restored.session)
  }
}

@Test func aStoredPinCannotClaimAnotherProfilesWebsiteData() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let (pin, foreign) = try store.update { session in
      let window = session.newWindow()
      let pin = try session.open("swift.org", in: window)
      try session.pin(pin, in: window, scope: .window)
      return (pin, try session.createWorkspace("private"))
    }
    try execute(
      """
      UPDATE records SET payload = json_set(payload, '$.pin.workspace', '\(foreign.uuidString)')
      WHERE id = '\(pin.uuidString)'
      """, on: file)
    let before = try Data(contentsOf: file)
    #expect(throws: CommandError.self) { try BrowserStore(file: file) }
    #expect(try Data(contentsOf: file) == before)
  }
}

@Test func aSavedSharedSelectionMustReferenceAVisibleWindowPin() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let pin = try store.update { session in
      let window = session.newWindow()
      let pin = try session.open("swift.org", in: window)
      try session.pin(pin, in: window, scope: .window)
      try session.createWorkspace("private")
      try session.switchWorkspace("private", in: window)
      try session.select(pin, in: window)
      return pin
    }
    try execute(
      """
      UPDATE records SET payload = json_set(payload, '$.pin.scope', 'workspace')
      WHERE id = '\(pin.uuidString)'
      """, on: file)
    #expect(throws: CommandError.self) { try BrowserStore(file: file) }
  }
}

@Test func aSleepingPinCannotBeRestoredAsAnotherProfilesActivePage() throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let id = try store.update { session in
      let window = session.newWindow()
      let pin = try session.open("swift.org", in: window)
      try session.pin(pin, in: window, scope: .window)
      try session.open("example.com", in: window)
      try session.createWorkspace("private")
      try session.switchWorkspace("private", in: window)
      try session.select(pin, in: window)
      return pin
    }
    try execute(
      """
      UPDATE records SET payload = json_set(payload, '$.pin.isUnloaded', json('true'))
      WHERE id = '\(id.uuidString)'
      """, on: file)
    #expect(throws: CommandError.self) { try BrowserStore(file: file) }
  }
}

@Test(arguments: [
  ("$.pin.start", "file:///tmp/secret"), ("$.pin.start", "about:blank"),
  ("$.pin.start", "https://user:pass@work.example"),
  ("$.address", "https://login.example/code?state=token"),
  ("$.address", "https://work.example/changed-while-asleep"),
])
func restorationRejectsUnusableOrOutOfScopePinAddresses(_ field: String, _ value: String) throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let id = try store.update { session in
      let window = session.newWindow()
      let pin = try session.open("work.example", in: window)
      try session.pin(pin, in: window, scope: .window)
      if value.contains("asleep") { try session.closeTab(pin, in: window) }
      return pin
    }
    try execute(
      """
      UPDATE records SET payload = json_set(payload, '\(field)', '\(value)')
      WHERE id = '\(id.uuidString)'
      """, on: file)
    #expect(throws: CommandError.self) { try BrowserStore(file: file) }
  }
}

@Test(arguments: [("name", " untrimmed"), ("icon", "https://example.org/icon.png")])
func restoredPinLabelsMustObeyTheSameRulesAsNewOnes(_ key: String, _ value: String) throws {
  try withDatabase { file in
    let store = try BrowserStore(file: file)
    let id = try store.update { session in
      let window = session.newWindow()
      let pin = try session.open("work.example", in: window)
      try session.pin(pin, in: window, scope: .workspace)
      return pin
    }
    try execute(
      """
      UPDATE records SET payload = json_set(payload, '$.pin.\(key)', '\(value)')
      WHERE id = '\(id.uuidString)'
      """, on: file)
    #expect(throws: CommandError.self) { try BrowserStore(file: file) }
  }
}
