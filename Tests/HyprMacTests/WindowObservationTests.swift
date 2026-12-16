import ApplicationServices
import Testing

@testable import HyprMacKit

@Test func anAppThatIsStillLaunchingGetsASecondChanceToReportWindowMoves() {
  var events = WindowNotifications()
  let retry = events.register { name in
    name == kAXWindowMovedNotification ? .cannotComplete : .success
  }
  #expect(retry)
  var requested: [String] = []
  let complete = events.register { name in
    requested.append(name)
    return .success
  }
  #expect(!complete)
  #expect(requested == [kAXWindowMovedNotification])
}

@Test func anUnresponsiveAppCannotCauseAnEndlessRefreshLoop() {
  var events = WindowNotifications()
  for _ in 0..<4 { _ = events.register { _ in .cannotComplete } }
  #expect(!events.register { _ in .cannotComplete })
}
