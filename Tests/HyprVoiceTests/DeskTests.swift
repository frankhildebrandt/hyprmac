import Foundation
import HyprDictation
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func aFailedCaptureDoesNotLabelTheOverlayWithThePreviousAppOrModel() async throws {
  let access = DictationAccess()
  access.trusted = { true }
  access.current = { focus() }
  let desk = try await DesktopLink(access)
  defer { desk.close() }
  let voice = runtime()
  voice.link = desk.link
  try voice.hold(.start)
  try await waitForVoice { voice.state.dictation.phase == .listening }
  #expect(voice.state.target?.name == "Private Mail")
  #expect(voice.state.profile?.model == .apple)
  try voice.hold(.cancel)

  access.current = { nil }
  try voice.hold(.start)
  try await waitForVoice { voice.state.failure == .noTarget }
  #expect(voice.state.target == nil)
  #expect(voice.state.profile == nil)
  #expect(voice.state.dictation.phase == .idle)
}

@Test @MainActor func theDesktopKeepsAXObjectsAndConsumesItsInsertionOnce() async throws {
  let desk = DictationAccess()
  desk.trusted = { true }
  desk.current = { focus() }
  let inserted = Insertions()
  desk.insert = inserted.insert
  let handle = try #require(await desk.capture())
  #expect(handle.bundle == "private.app")
  #expect(handle.target.focus.field == nil)
  #expect(desk.matches(handle.id))
  #expect(await desk.deliver("Erster Text", id: handle.id))
  #expect(!desk.matches(handle.id))
  #expect(!(await desk.deliver("Zweiter Text", id: handle.id)))
  #expect(inserted.words == ["Erster Text"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func desktopLinkChecksTheFieldAtEachStepAndDropsTheTicketOnDisconnect() async throws {
  let access = DictationAccess()
  var selected = focus()
  access.current = { selected }
  access.trusted = { true }
  let inserted = Insertions()
  access.insert = inserted.insert
  let desk = try await DesktopLink(access)
  defer { desk.close() }
  let client = desk.link
  let field = await client.capture()
  let first = try #require(field?.ticket)
  #expect(await client.matches(first))
  selected = focus(pid: 128002)
  #expect(!(await client.matches(first)))
  #expect(!(await client.deliver("wrong", to: first)))
  selected = focus(secure: true)
  let denied = await client.capture()
  #expect(denied == nil)
  selected = focus()
  let another = await client.capture()
  let second = try #require(another?.ticket)
  #expect(await client.deliver("Text\nmit Umlauten äöü", to: second))
  #expect(inserted.words == ["Text\nmit Umlauten äöü"])
  let last = await client.capture()
  let third = try #require(last?.ticket)
  let (notifications, continuation) = AsyncStream<Void>.makeStream()
  client.ended = { continuation.finish() }
  desk.service.stop()
  for await _ in notifications {}
  #expect(!access.matches(third))
  #expect(!(await client.deliver("stale", to: third)))
}

@Test(.timeLimit(.minutes(1))) @MainActor
func theDesktopOwnsFocusAndPasteWhenOnlyHyprMacHasPermission() async throws {
  let access = DictationAccess()
  var selected = focus()
  access.current = { selected }
  access.trusted = { true }
  let inserted = Insertions()
  access.insert = inserted.insert
  let desk = try await DesktopLink(access)
  defer { desk.close() }
  let voice = runtime()
  voice.trusted = { false }
  voice.target = {
    Issue.record("Voice queried AX directly")
    return nil
  }
  voice.link = desk.link
  try voice.hold(.start)
  try await waitForVoice { voice.state.dictation.phase == .listening }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted.words == ["Geheime Nachricht"])
  #expect(voice.state.pending == nil)
  try voice.hold(.start)
  try await waitForVoice { voice.state.dictation.phase == .listening }
  selected = focus(pid: 328203)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted.words.count == 1)
  #expect(voice.state.pending == "Geheime Nachricht")
}

@Test(.timeLimit(.minutes(1))) @MainActor
func remoteStartsNeedConfirmationAndQuickReleasesAndDisconnectsCannotLeaveAudioRunning()
  async throws
{
  let access = DictationAccess()
  access.current = { focus() }
  access.trusted = { true }
  let desk = try await DesktopLink(access)
  defer { desk.close() }
  let voice = runtime()
  voice.trusted = { false }
  var recordings = 0
  let capture = voice.capture
  voice.capture = { model in
    recordings += 1
    return try capture(model)
  }
  voice.attach(desk.link) {}
  try voice.hold(.start)
  try voice.hold(.stop)
  try voice.execute(.start, remote: true)
  try await waitForVoice { voice.state.confirmation == .start }
  #expect(recordings == 0)
  try voice.execute(.start)
  try await waitForVoice { voice.state.dictation.phase == .listening }
  #expect(recordings == 1)
  desk.service.stop()
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.link == nil)
  #expect(voice.state.pending == nil)
  #expect(throws: VoiceFailure.accessibility) { try voice.execute(.start) }
}

@Test @MainActor func theSetupUsesOneSourceForTheShortcutAndShowsDesktopAccess() throws {
  let setup = VoiceSetup()
  setup.settings = try config("bind('rightalt','voice.hold')")
  #expect(!setup.hasAccess)
  setup.viaHyprMac = true
  #expect(setup.hasAccess)
  #expect(!setup.observeOption)
  setup.trusted = true
  #expect(!setup.observeOption)
  setup.viaHyprMac = false
  #expect(setup.observeOption)
}

@Test @MainActor func theOverlayReceivesWindowGeometryButNoAXObjectsOverIPC() async throws {
  let access = DictationAccess()
  access.trusted = { true }
  let box = CGRect(x: 830, y: 120, width: 390, height: 630)
  let caret = CGRect(x: 1170, y: 534, width: 1, height: 20)
  access.current = {
    Target(name: "Chat", bundle: "chat", focus: focus().focus, anchor: caret, windowBounds: box)
  }
  let ticket = try #require(await access.capture())
  let data = try JSONEncoder().encode(ticket)
  let target = try JSONDecoder().decode(FieldTicket.self, from: data).target
  #expect(target.windowBounds == box)
  #expect(target.anchor == caret)
  #expect(target.focus.window == nil)
  #expect(target.focus.field == nil)
  var legacy = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
  legacy.removeValue(forKey: "windowBounds")
  let older = try JSONDecoder().decode(
    FieldTicket.self, from: JSONSerialization.data(withJSONObject: legacy))
  #expect(older.target.windowBounds == nil)
  #expect(older.target.anchor == caret)
}
