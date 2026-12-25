import Foundation
import HyprDictation
import HyprIPC
import HyprVoice
import Testing

/// Answers every mode with its name, so that a test can see which one ran.
@MainActor private func editing(_ voice: VoiceRuntime) -> Insertions {
  voice.rewriter = { mode, _ in { text, _ in "\(mode.id): \(text)" } }
  let inserted = Insertions()
  voice.insert = inserted.insert
  return inserted
}

@Test(.timeLimit(.minutes(1))) @MainActor
func theModeChosenWhileSpeakingAppliesToThisDictationOnly() async throws {
  let voice = runtime()
  let inserted = editing(voice)
  try voice.hold(.start)
  #expect(voice.state.mode == nil)
  try voice.hold(.mode)
  try voice.hold(.mode)
  #expect(voice.state.mode?.id == "english")
  #expect(voice.state.dictation.phase == .listening)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted.words == ["english: Geheime Nachricht"])
  try voice.hold(.start)
  #expect(voice.state.mode == nil)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted.words.last == "Geheime Nachricht")
}

@Test @MainActor func theLastModeIsFollowedByTheUneditedText() throws {
  let voice = runtime()
  _ = editing(voice)
  voice.settings = try config("option('mode', 'english')")
  try voice.hold(.start)
  #expect(voice.state.mode?.id == "english")
  try voice.execute(.mode)
  #expect(voice.state.mode == nil)
  try voice.execute(.mode)
  #expect(voice.state.mode?.id == "proofread")
  try voice.execute(.cancel)
}

@Test @MainActor func withoutALanguageModelThereIsNoModeToChoose() throws {
  let voice = runtime()
  voice.settings = try config("option('mode', 'proofread') mode('english', {engine='chatgpt'})")
  try voice.hold(.start)
  #expect(voice.state.modes.isEmpty)
  #expect(voice.state.mode == nil)
  #expect(throws: CommandError.self) { try voice.execute(.mode) }
  try voice.execute(.cancel)
  voice.rewriter = { mode, _ in
    guard mode.engine == .chatgpt else { return nil }
    return { text, _ in text }
  }
  try voice.hold(.start)
  #expect(voice.state.modes.map(\.id) == ["english"])
  #expect(voice.state.mode == nil)
  try voice.execute(.cancel)
}

@Test @MainActor func anExternalModeChangeNeedsALocalConfirmation() throws {
  let voice = runtime()
  _ = editing(voice)
  #expect(throws: CommandError.self) { try voice.execute(.mode, remote: true) }
  try voice.hold(.start)
  try voice.execute(.mode, remote: true)
  #expect(voice.state.confirmation == .mode)
  #expect(voice.state.action == .mode)
  #expect(voice.state.mode == nil)
  try voice.execute(.mode)
  #expect(voice.state.confirmation == nil)
  #expect(voice.state.mode?.id == "proofread")
  try voice.execute(.cancel)
}

@Test(.timeLimit(.minutes(1)), arguments: [("english", true), ("proofread", false)]) @MainActor
func onlyModesThatRestructureTheTextMayAddLines(_ mode: String, allowed: Bool) async throws {
  let voice = runtime()
  voice.settings = try config("option('mode', '\(mode)')")
  voice.rewriter = { _, _ in { _, _ in "Hallo,\n\nGruß" } }
  let inserted = Insertions()
  voice.insert = inserted.insert
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted.words == [allowed ? "Hallo,\n\nGruß" : "Geheime Nachricht"])
}

@Test func shiftChangesTheModeOnlyWhileRecordingAndOnlyWhenBound() {
  func actions(_ events: [RightOption.Event], modes: Bool = true) -> [VoiceCommand] {
    var key = RightOption(modes: modes)
    return events.compactMap { key.receive($0) }
  }
  let tap: [RightOption.Event] = [.shiftDown, .shiftUp]
  #expect(actions([.down, .threshold] + tap + tap + [.up]) == [.start, .mode, .mode, .stop])
  #expect(actions([.down] + tap + [.threshold, .up]) == [])
  #expect(actions([.down, .threshold] + tap + [.up], modes: false) == [.start, .cancel])
  #expect(
    actions([.down, .threshold, .shiftDown, .chord, .shiftUp, .up]) == [.start, .mode, .cancel])
}

@Test func theModeKeyNeedsTheHoldOnRightOption() throws {
  let bound = try config("bind('rightalt', 'voice.hold') bind('rightalt+shift', 'voice.mode')")
  #expect(bound.modeKey)
  #expect(bound.carbon.isEmpty)
  #expect(try !config("bind('rightalt', 'voice.hold')").modeKey)
  #expect(try config("bind('ctrl+alt+m', 'voice.mode')").carbon == ["ctrl+alt+m": ["voice.mode"]])
  for source in [
    "bind('rightalt+shift', 'voice.mode')",
    "bind('rightalt', 'voice.hold') bind('rightalt+shift', 'voice.cancel')",
  ] {
    #expect(throws: CommandError.self) { try config(source) }
  }
}
