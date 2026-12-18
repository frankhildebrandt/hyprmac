import TerminalWindow
import Testing

@Test func onlyAnActualPresentAfterEncodingCounts() throws {
  for invalid in [0.9, 1.05, Double.nan, Double.infinity] {
    #expect(throws: Presentation.Failure.self) {
      _ = try Presentation(start: 1, encoded: 1.1, presented: invalid)
    }
  }
  let sample = try Presentation(start: 1, encoded: 1.125, presented: 1.25)
  #expect(sample.toEncodedMS == 125)
  #expect(sample.toPresentMS == 250)
}

@Test func aDroppedFrameIsReportedEvenWhenTheCallbackReturned() {
  #expect(throws: Presentation.Failure.noTimestamp) {
    _ = try Presentation(start: 1, encoded: 1.125, presented: 0)
  }
}

@Test func missingTimingCannotPreventTheFollowingFramesFromBeingChecked() throws {
  var attempts = 0
  let snapshot = try Presentation.measure {
    attempts += 1
    return try Presentation(start: 1, encoded: 1.125, presented: 0)
  }
  #expect(snapshot == nil)
  #expect(attempts == 2)
  let echo = try Presentation.measure {
    try Presentation(start: 2, encoded: 2.125, presented: 2.25)
  }
  #expect(echo?.toPresentMS == 250)
}

@Test func aRedrawKeepsTheOriginalClockAndRejectsBrokenTiming() throws {
  var attempts = 0
  let measured = try Presentation.measure {
    attempts += 1
    return try Presentation(start: 1, encoded: 1.125, presented: attempts == 1 ? 0 : 1.5)
  }
  #expect(measured?.toPresentMS == 500)
  #expect(attempts == 2)

  attempts = 0
  #expect(throws: Presentation.Failure.invalidOrder(start: 2, encoded: 2.25, presented: 2.125)) {
    _ = try Presentation.measure {
      attempts += 1
      return try Presentation(start: 2, encoded: 2.25, presented: 2.125)
    }
  }
  #expect(attempts == 1)
}
