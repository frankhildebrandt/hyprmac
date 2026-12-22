import HyprVoice
import Testing

@Test func holdShowsRevisionsAndDeliversOnlyTheFinalUtteranceOnRelease() throws {
  var dictation = Dictation()
  let started = dictation.begin()
  let id = try #require(started)
  dictation.update("Wir sind", for: id)
  dictation.update("Wir senden", for: id)
  #expect(dictation.preview == "Wir senden")
  #expect(dictation.complete("zu früh", for: id) == nil)
  #expect(dictation.release() == id)
  #expect(dictation.complete(" Wir senden es morgen. ", for: id) == "Wir senden es morgen.")
  #expect(dictation.preview.isEmpty)
  #expect(dictation.complete("Doppelt", for: id) == nil)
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
  #expect(d.complete("Vorher", for: old) == nil)
  #expect(d.complete("Jetzt", for: current) == "Jetzt")
}

@Test func silentOrUnsafeResultsLeaveTheOriginalSelectionUntouched() throws {
  for result in [" \r\n\t", "\u{1B}[3~", "ok\u{0}"] {
    var d = Dictation()
    let started = d.begin()
    let id = try #require(started)
    _ = d.release()
    #expect(d.complete(result, for: id) == nil)
    #expect(d.phase == .idle)
  }
}
