import Foundation
import HyprVoice
import Testing

@Test @MainActor func theRecordingClockStopsWhenTheHoldEnds() throws {
  let voice = runtime()
  try voice.hold(.start)
  let now = Date()
  #expect(voice.state.recordingTime(at: now.addingTimeInterval(-2)) == "00:00")
  #expect(voice.state.recordingTime(at: now.addingTimeInterval(74)) == "01:14")
  try voice.hold(.stop)
  #expect(voice.state.recordingTime(at: now.addingTimeInterval(74)) == "00:00")
  try voice.execute(.cancel)
  try voice.hold(.start)
  #expect(voice.state.recordingTime(at: Date().addingTimeInterval(9)) == "00:09")
  try voice.execute(.cancel)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func listeningShowsOnlyTheMeterUntilTheFirstPreviewAndCancellingClosesBoth() async throws {
  let voice = runtime()
  var appearances = [VoiceState.Overlay]()
  voice.changed = { [weak voice] in
    if let voice { appearances.append(voice.state.overlay) }
  }
  #expect(voice.state.overlay == .hidden)
  try voice.hold(.start)
  #expect(appearances == [.meter])
  try await waitForVoice { !voice.state.words.isEmpty }
  #expect(appearances == [.meter, .meterAndTranscript])
  try voice.execute(.cancel)
  #expect(appearances.last == .hidden)
}

@Test @MainActor func theRecordingNeverHidesARequiredConfirmationOrCopyAction() throws {
  let voice = runtime()
  try voice.execute(.start, remote: true)
  #expect(voice.state.overlay == .notice)
  try voice.execute(.start)
  let id = try #require(voice.state.dictation.id)
  voice.state.dictation.update(" \n ", for: id)
  #expect(voice.state.overlay == .meter)
  voice.state.dictation.update("Vorläufig", for: id)
  try voice.execute(.stop, remote: true)
  #expect(voice.state.overlay == .notice)
  #expect(voice.state.action == .stop)
  try voice.execute(.cancel)
  voice.state.pending = "Zum Kopieren"
  #expect(voice.state.overlay == .notice)
  #expect(voice.state.action == .copy)
  try voice.execute(.cancel)
  voice.state.failure = .protectedField
  #expect(voice.state.overlay == .notice)
}

@Test func bothPanelsFitTheFocusedWindowAndKeepClearOfTheCaret() {
  let screen = CGRect(x: -1600, y: 40, width: 1600, height: 900)
  let window = CGRect(x: -950, y: 90, width: 360, height: 720)
  for y in [110.0, 765] {
    let caret = CGRect(x: -614, y: y, width: 0, height: 21)
    let pair = OverlayPlacement.panels(for: caret, window: window, available: screen)
    #expect(pair.meter.midX == pair.transcript.midX)
    #expect(pair.meter.minY - pair.transcript.maxY == 8)
    #expect(window.insetBy(dx: 10, dy: 10).contains(pair.meter))
    #expect(window.insetBy(dx: 10, dy: 10).contains(pair.transcript))
    #expect(pair.meter.width < pair.transcript.width)
    #expect(y < 500 ? pair.transcript.minY > caret.maxY : pair.meter.maxY < caret.minY)
  }
}

@Test func aShortDialogKeepsItsWidthButMakesRoomAboveTheInsertionPoint() {
  let screen = CGRect(x: 0, y: 30, width: 1400, height: 870)
  let window = CGRect(x: 600, y: 400, width: 332, height: 230)
  let caret = CGRect(x: 610, y: 510, width: 1, height: 20)
  let pair = OverlayPlacement.panels(for: caret, window: window, available: screen)
  #expect(pair.transcript.minY > caret.maxY)
  #expect(pair.transcript.minX >= window.minX)
  #expect(pair.transcript.maxX <= window.maxX)
  #expect(screen.contains(pair.meter))
  let fallback = OverlayPlacement.panels(for: nil, window: nil, available: screen)
  #expect(fallback.meter.midX == screen.midX)
  #expect(screen.contains(fallback.meter.union(fallback.transcript)))
}

@Test func voiceBarsRetainRecentPeaksAndFallQuietWhenNoSignalArrives() {
  var trace = VoiceTrace()
  trace.record(0.7, at: 2)
  trace.record(0.1, at: 2.01)
  trace.record(0.5, at: 2.04)
  #expect(trace.levels.suffix(2) == [0.7, 0.5])
  trace.record(0.2, at: 2.12)
  #expect(trace.levels.suffix(4) == [0.7, 0.5, 0, 0.2])
  trace.record(0, at: 90)
  #expect(trace.levels.count == 45)
  #expect(trace.levels.allSatisfy { $0 == 0 })
}

@Test(.timeLimit(.minutes(1))) @MainActor
func theMeterUsesTheActualCaptureAndClearsItBetweenRecordings() async throws {
  let voice = runtime()
  try voice.hold(.start)
  try await waitForVoice { !voice.state.words.isEmpty }
  #expect(voice.state.trace.levels.max() == 1)
  try voice.execute(.cancel)
  #expect(voice.state.trace.levels.allSatisfy { $0 == 0 })
  try voice.hold(.start)
  #expect(voice.state.trace.levels.allSatisfy { $0 == 0 })
  try voice.execute(.cancel)
}

@Test func windowOnlyGeometryKeepsBothPanelsInsideTheFocusedWindow() {
  let screen = CGRect(x: 0, y: 30, width: 1440, height: 870)
  let window = CGRect(x: 170, y: 402, width: 680, height: 306)
  let pair = OverlayPlacement.panels(for: window, window: window, available: screen)
  #expect(window.insetBy(dx: 10, dy: 10).contains(pair.meter.union(pair.transcript)))
  #expect(pair.meter.midX == window.midX)
}
