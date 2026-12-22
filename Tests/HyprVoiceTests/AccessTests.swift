import Foundation
import HyprIPC
import HyprVoice
import Synchronization
import Testing

@Test @MainActor func confidentialTargetsBlockCaptureAndMovedFocusOffersLocalCopyOnly() async throws
{
  let secure = runtime()
  let input = secure.capture
  var starts = 0
  secure.capture = {
    starts += 1
    return try input()
  }
  secure.target = { focus(secure: true) }
  #expect(throws: (any Error).self) { try secure.execute(.start) }
  #expect(starts == 0)
  try secure.execute(.cancel)
  let voice = runtime()
  try voice.execute(.start)
  voice.target = { focus(pid: 128002) }
  try voice.execute(.stop)
  let deadline = ContinuousClock.now.advanced(by: .seconds(2))
  while voice.state.dictation.phase != .idle, .now < deadline {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(voice.state.pending == "Geheime Nachricht")
  var clipboard = ""
  voice.copy = {
    clipboard = $0
    return true
  }
  #expect(throws: (any Error).self) { try voice.execute(.start) }
  #expect(clipboard.isEmpty)
  try voice.execute(.copy)
  #expect(clipboard == "Geheime Nachricht")
  #expect(voice.state.pending == nil)
}

@Test @MainActor func accessibilityIsRequiredBeforeCheckingTheTargetOrRecording() throws {
  for remote in [false, true] {
    let voice = runtime()
    voice.trusted = { false }
    var checked = false
    voice.target = {
      checked = true
      return focus()
    }
    #expect(throws: (any Error).self) { try voice.execute(.start, remote: remote) }
    #expect(!checked)
    #expect(voice.state.dictation.phase == .idle)
    #expect(!voice.state.visible)
    try voice.execute(.cancel)
  }
}

@Test @MainActor func cloudOptInDoesNotTransferToAnotherAppDuringDictation() async throws {
  let voice = runtime()
  voice.settings = try config("app('private.app', {model='openai'})")
  voice.cloudKey = { "fake-test-key" }
  voice.cloudSend = { _ in
    Issue.record("Audio from a changed target must not be sent")
    return (Data(), 403)
  }
  try voice.hold(.start)
  voice.target = { focus(pid: 128002) }
  try voice.hold(.stop)
  let deadline = ContinuousClock.now.advanced(by: .seconds(2))
  while voice.state.dictation.phase != .idle, .now < deadline {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(voice.state.failure == .noTarget)
  #expect(voice.state.pending == nil)
}

@Test @MainActor func theSelectedCloudAdapterSeesOnlyTheReleasedClipAndNoPersonalTerms()
  async throws
{
  let voice = runtime()
  voice.settings = try config(
    """
    app("private.app", {model="openai",locale="de-DE"})
    replace("*", "Schule", "Privatwort")
    """)
  voice.cloudKey = { "fake-test-key" }
  let uploads = Mutex(0)
  voice.cloudSend = { request in
    uploads.withLock { $0 += 1 }
    let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    #expect(body.contains("RIFF"))
    #expect(!body.contains("Privatwort"))
    #expect(!body.contains("private.app"))
    return (Data(#"{"text":"Schule"}"#.utf8), 200)
  }
  var inserted = [String]()
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.hold(.start)
  let deadline = ContinuousClock.now.advanced(by: .seconds(2))
  while voice.state.words.isEmpty && .now < deadline { await Task.yield() }
  #expect(voice.state.words == "Noch offen")
  #expect(uploads.withLock { $0 } == 0)
  try voice.hold(.stop)
  while voice.state.dictation.phase != .idle, .now < deadline {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(uploads.withLock { $0 } == 1)
  #expect(inserted == ["Privatwort"])
}

@Test @MainActor func releasingAHoldAfterPermissionLossNeverPastes() async throws {
  let voice = runtime()
  try voice.hold(.start)
  voice.trusted = { false }
  try voice.hold(.stop)
  let deadline = ContinuousClock.now.advanced(by: .seconds(2))
  while voice.state.dictation.phase != .idle, .now < deadline {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(voice.state.pending == "Geheime Nachricht")
}
