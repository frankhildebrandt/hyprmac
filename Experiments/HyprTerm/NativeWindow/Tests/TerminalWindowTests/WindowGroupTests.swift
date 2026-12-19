import TerminalWindow
import Testing

@MainActor private final class TestWindow: ManagedTerminalWindow {
  var focused = false
  var requested = 0
  var canRequest = true
  var quitting = false
  var inBackground = false

  func sendToBackground() -> Bool {
    guard focused else { return false }
    inBackground = true
    focused = false
    return true
  }

  func reveal() -> Bool {
    inBackground = false
    focused = true
    return true
  }

  func requestClose(quitting: Bool) -> Bool {
    self.quitting = quitting
    requested += 1
    return canRequest
  }
}

@Test @MainActor
func closingTargetsOnlyTheFocusedWindowAndKeepsItsSibling() throws {
  let group = TerminalWindows<TestWindow>()
  let first = TestWindow()
  let other = TestWindow()
  try #require(group.beginOpening())
  group.opened(first)
  try #require(group.beginOpening())
  group.opened(other)
  #expect(group.focused == nil)
  #expect(!group.closeFocused())
  first.focused = true
  #expect(group.closeFocused())
  #expect(first.requested == 1)
  #expect(other.requested == 0)
  group.closed(first)
  #expect(!group.isEmpty)
  other.focused = true
  #expect(group.focused === other)
  group.closed(other)
  #expect(group.isEmpty)
}

@Test @MainActor
func inFlightOpensKeepTheAppAliveAfterTheLastWindowExits() throws {
  let group = TerminalWindows<TestWindow>()
  let first = TestWindow()
  let next = TestWindow()
  try #require(group.beginOpening())
  try #require(group.beginOpening())
  group.opened(first)
  group.closed(first)
  #expect(!group.isEmpty)
  group.opened(next)
  group.closed(next)
  #expect(group.isEmpty)
}

@Test @MainActor
func quittingClosesWindowsOneAtATimeAndHonorsKeepOpen() throws {
  let group = TerminalWindows<TestWindow>()
  let first = TestWindow()
  let other = TestWindow()
  for window in [first, other] {
    try #require(group.beginOpening())
    group.opened(window)
  }
  first.focused = true
  #expect(!group.requestQuit())
  #expect(!group.requestQuit())
  #expect(first.requested == 1)
  #expect(other.requested == 0)
  #expect(!group.beginOpening())
  group.keptOpen(first)
  group.closed(first)
  #expect(other.requested == 0)
  #expect(!group.requestQuit())
  #expect(other.requested == 1)
  group.closed(other)
  #expect(group.requestQuit())
}

@Test @MainActor
func quittingAdvancesOnlyWhenTheRequestedWindowFinishes() throws {
  let group = TerminalWindows<TestWindow>()
  let target = TestWindow()
  let other = TestWindow()
  let exited = TestWindow()
  for window in [target, other, exited] {
    try #require(group.beginOpening())
    group.opened(window)
  }
  target.focused = true
  #expect(!group.requestQuit())
  group.closed(exited)
  #expect(other.requested == 0)
  group.closed(target)
  #expect(other.requested == 1)
  group.closed(other)
  #expect(group.isEmpty)
}

@Test @MainActor
func aWindowWithAnotherConfirmationDoesNotLockTheApplicationInQuit() throws {
  let group = TerminalWindows<TestWindow>()
  let busy = TestWindow()
  try #require(group.beginOpening())
  group.opened(busy)
  busy.canRequest = false
  #expect(!group.requestQuit())
  #expect(group.beginOpening())
}

@Test @MainActor
func theLastWindowCanLeaveTheDesktopAndReopenWithTheSameSession() throws {
  let group = TerminalWindows<TestWindow>()
  let window = TestWindow()
  try #require(group.beginOpening())
  group.opened(window)
  window.focused = true
  let first = try #require(group.sessions.first)
  #expect(first.state == .current)
  #expect(!group.shouldShowPickerOnReopen)
  try #require(group.backgroundFocused())
  #expect(group.focused == nil)
  #expect(!group.isEmpty)
  #expect(group.shouldShowPickerOnReopen)
  #expect(group.sessions.first?.state == .background)
  #expect(group.sessions.first?.id == first.id)
  try #require(group.activate(first.id))
  #expect(group.focused === window)
  #expect(group.sessions == [first])
  #expect(!group.shouldShowPickerOnReopen)
  #expect(window.requested == 0)
  group.closed(window)
  #expect(!group.shouldShowPickerOnReopen)
  #expect(!group.activate(first.id))
}

@Test @MainActor
func appQuitChecksHiddenJobsAndDoesNotLetTheDockInterceptTheDecision() throws {
  let group = TerminalWindows<TestWindow>()
  let window = TestWindow()
  try #require(group.beginOpening())
  group.opened(window)
  window.focused = true
  try #require(group.backgroundFocused())
  let session = try #require(group.sessions.first)
  #expect(!group.requestQuit())
  #expect(window.quitting)
  #expect(!group.shouldShowPickerOnReopen)
  #expect(!group.activate(session.id))
  group.keptOpen(window)
  #expect(group.activate(session.id))
  #expect(group.closeFocused())
  #expect(!window.quitting)
}
