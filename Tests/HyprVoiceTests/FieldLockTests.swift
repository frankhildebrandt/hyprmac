import ApplicationServices
import Foundation
import HyprDictation
import HyprVoice
import Testing

@MainActor private struct BackgroundField {
  let window = AXUIElementCreateApplication(52001)
  let field = AXUIElementCreateApplication(52002)
  var values: [String: CFTypeRef] = [:]

  init() {
    values[kAXRoleAttribute] = kAXTextAreaRole as CFString
    values[kAXWindowAttribute] = window
    select(12)
  }

  mutating func select(_ location: Int) {
    var range = CFRange(location: location, length: 0)
    values[kAXSelectedTextRangeAttribute] = AXValueCreate(.cfRange, &range)
  }

  var target: Target {
    Target(
      name: "Chat", bundle: "example.chat",
      focus: Focus(
        pid: 52, window: window, field: field, selection: NSRange(location: 12, length: 0),
        secure: false),
      anchor: nil)
  }

  func reachable(secure: Bool = false) -> Bool {
    target.isReachable(secure: secure) { element, key in
      #expect(CFEqual(element, field))
      return values[key]
    }
  }
}

@Test @MainActor func aFieldStaysReachableWithoutTheKeyboardFocus() {
  var background = BackgroundField()
  #expect(background.reachable())
  background.values[kAXWindowAttribute] = nil
  #expect(background.reachable())
}

@Test @MainActor func aClosedOrChangedFieldIsNoLongerReachable() {
  var closed = BackgroundField()
  closed.values = [:]
  #expect(!closed.reachable())
  var edited = BackgroundField()
  edited.select(13)
  #expect(!edited.reachable())
  var moved = BackgroundField()
  moved.values[kAXWindowAttribute] = AXUIElementCreateApplication(52003)
  #expect(!moved.reachable())
}

@Test @MainActor func aProtectedFieldAnywhereReleasesTheLock() {
  var background = BackgroundField()
  #expect(!background.reachable(secure: true))
  background.values[kAXSubroleAttribute] = kAXSecureTextFieldSubrole as CFString
  #expect(!background.reachable())
}

@Test(.timeLimit(.minutes(1)), arguments: [VoiceModel.apple, .groqTurbo]) @MainActor
func theDictationReachesItsFieldWhileAnotherWindowHasTheFocus(_ model: VoiceModel) async throws {
  let voice = runtime()
  voice.settings = try config("app('private.app', {model='\(model.rawValue)'})")
  voice.cloudKey = { _ in "fake-test-key" }
  voice.cloudSend = { _ in (Data(#"{"text":"Geheime Nachricht"}"#.utf8), 200) }
  let inserted = Insertions()
  voice.insert = inserted.insert
  voice.reachable = { $0.focus.pid == 128001 }
  try voice.hold(.start)
  voice.target = { focus(pid: 128002) }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted.words == ["Geheime Nachricht"])
  #expect(voice.state.pending == nil)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aPasswordFieldInFrontKeepsTheTextOutOfEveryField() async throws {
  let voice = runtime()
  voice.reachable = { _ in true }
  try voice.hold(.start)
  voice.target = { focus(secure: true, pid: 128002) }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.pending == "Geheime Nachricht")
}

@Test @MainActor func theDesktopKeepsATicketForAFieldInTheBackground() async throws {
  let access = DictationAccess()
  access.trusted = { true }
  access.current = { focus() }
  access.reachable = { $0.focus.pid == 128001 }
  let inserted = Insertions()
  access.insert = inserted.insert
  let ticket = try #require(await access.capture())
  access.current = { focus(pid: 128002) }
  #expect(access.matches(ticket.id))
  access.current = { nil }
  #expect(await access.deliver("Hallo", id: ticket.id))
  #expect(inserted.words == ["Hallo"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aMissedTextAppearsWhereTheUserIsWorkingNow() async throws {
  let voice = runtime()
  voice.insert = { _, _ in false }
  try voice.hold(.start)
  #expect(voice.state.overlayTarget(frontmost: 128002)?.name == "Private Mail")
  try voice.hold(.stop)
  try await waitForVoice { voice.state.pending != nil }
  #expect(voice.state.overlayTarget(frontmost: 128001)?.name == "Private Mail")
  #expect(voice.state.overlayTarget(frontmost: 128002) == nil)
}
