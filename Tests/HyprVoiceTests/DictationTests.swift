import HyprVoice
import Testing

@Test func holdShowsRevisionsAndDeliversOnlyTheFinalUtteranceOnRelease() throws {
  var dictation = Dictation()
  let started = dictation.begin()
  let id = try #require(started)
  dictation.update("Wir sind", for: id)
  dictation.update("Wir senden", for: id)
  #expect(dictation.preview == "Wir senden")
  #expect(try dictation.complete("zu früh", for: id) == nil)
  #expect(dictation.release() == id)
  #expect(try dictation.complete(" Wir senden es morgen. ", for: id) == "Wir senden es morgen.")
  #expect(dictation.preview.isEmpty)
  #expect(try dictation.complete("Doppelt", for: id) == nil)
}

@Test func cancellationAndRepeatedKeyEventsCannotAffectAnotherRecording() throws {
  var d = Dictation()
  let started = d.begin()
  let old = try #require(started)
  #expect(d.begin() == nil)
  #expect(d.release() == old)
  #expect(d.release() == nil)
  d.cancel()
  let next = d.begin()
  let current = try #require(next)
  d.update("Jetzt", for: current)
  d.update("Vorher", for: old)
  #expect(d.preview == "Jetzt")
  #expect(d.release() == current)
  #expect(try d.complete("Vorher", for: old) == nil)
  #expect(try d.complete("Jetzt", for: current) == "Jetzt")
}

private func finish(_ result: String) throws -> String? {
  var d = Dictation()
  let started = d.begin()
  let id = try #require(started)
  _ = d.release()
  defer { #expect(d.phase == .idle) }
  return try d.complete(result, for: id)
}

@Test func silentResultsLeaveTheOriginalSelectionUntouched() throws {
  #expect(try finish(" \r\n\t") == nil)
}

@Test func unsafeResultsAreRejectedAsAnError() {
  for result in ["\u{1B}[3~", "ok\u{0}"] {
    #expect(throws: VoiceFailure.recognizer) { try finish(result) }
  }
}

@Test func tabsAndCarriageReturnsKeepTheRestOfTheDictation() throws {
  #expect(try finish("one\ttwo\rthree\r\nfour") == "one two\nthree\nfour")
}
