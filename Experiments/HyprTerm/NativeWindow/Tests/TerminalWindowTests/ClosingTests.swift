import TerminalWindow
import Testing

@Test func theSameCloseRequestCannotEndASessionTwice() {
  let close = SessionClose()
  #expect(close.respond(.end) == nil)
  #expect(close.request())
  #expect(!close.request())
  #expect(close.respond(.cancel) == .cancel)
  #expect(close.request())
  #expect(close.respond(.end) == .end)
  #expect(!close.request())
  #expect(close.respond(.end) == nil)
}

@Test func shellExitMakesAnOpenConfirmationObsolete() {
  let close = SessionClose()
  #expect(!close.canTerminate)
  #expect(close.request())
  close.stopped()
  #expect(close.canTerminate)
  #expect(close.respond(.end) == nil)
  #expect(!close.request())
}

@Test func aBusyShellCanContinueInTheBackgroundAndBeClosedAgainAfterReturning() {
  let close = SessionClose()
  #expect(close.request())
  #expect(close.choices == [.background, .cancel, .end])
  #expect(close.respond(.background) == .background)
  #expect(!close.canTerminate)
  #expect(!close.request())
  #expect(close.inBackground)
  close.reveal()
  #expect(!close.inBackground)
  #expect(close.request())
  #expect(close.respond(.cancel) == .cancel)
  #expect(close.request())
  #expect(close.respond(.end) == .end)
  #expect(!close.request())
}

@Test func quittingChecksParkedJobsWithoutOfferingToHideThemAgain() throws {
  let close = SessionClose()
  try #require(close.request())
  try #require(close.respond(.background) == .background)
  try #require(close.request(allowBackground: false))
  #expect(close.choices == [.cancel, .end])
  #expect(close.respond(.background) == nil)
  #expect(close.respond(.cancel) == .cancel)
  #expect(!close.inBackground)
  #expect(close.request())
  #expect(close.choices.contains(.background))
}
