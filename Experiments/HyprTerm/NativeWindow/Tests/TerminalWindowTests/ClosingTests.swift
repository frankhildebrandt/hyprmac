import TerminalWindow
import Testing

@Test func onlyAnExplicitConfirmationCanEndALiveSession() {
  let close = SessionClose()
  #expect(!close.respond(end: true))
  #expect(close.request())
  #expect(!close.request())
  #expect(!close.respond(end: false))
  #expect(close.request())
  #expect(close.respond(end: true))
  #expect(!close.request())
  #expect(!close.respond(end: true))
}

@Test func shellExitMakesAnOpenConfirmationObsolete() {
  let close = SessionClose()
  #expect(!close.canTerminate)
  #expect(close.request())
  close.stopped()
  #expect(close.canTerminate)
  #expect(!close.respond(end: true))
  #expect(!close.request())
}
