import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

@Test func aBackgroundChangeDoesNotRequestAnotherWindowOrChangeFocus() throws {
  var session = BrowserSession()
  let first = try session.activate("Work")
  let second = try session.activate("Docs")
  let tab = try session.open("https://swift.org", in: second)
  let original = session
  try session.pageChanged(tab, in: second, address: "https://swift.org", title: "Swift")
  let plan = WindowPresentation(previous: original, next: session, effect: .none)
  #expect(plan.create.isEmpty)
  #expect(plan.close.isEmpty)
  #expect(plan.update == [second])
  #expect(plan.focus == nil)
  #expect(!plan.update.contains(first))
}

@Test func firstLaunchAndExplicitActivationAreTheOnlyImplicitFocusChanges() throws {
  var session = BrowserSession()
  let first = try session.activate("Work")
  let second = try session.activate("Docs")
  let opening = WindowPresentation(previous: nil, next: session, effect: .none)
  #expect(opening.create == [first, second])
  #expect(opening.focus == second)
  let focus = WindowPresentation(previous: session, next: session, effect: .focus(first))
  #expect(focus.create.isEmpty)
  #expect(focus.focus == first)
  let previous = session
  try session.close(first)
  let closing = WindowPresentation(previous: previous, next: session, effect: .none)
  #expect(closing.close == [first])
  #expect(closing.focus == nil)
}

@Test func profileAndConfigChangesRefreshAllOpenWindowsWithoutRevealingClosedOnes() throws {
  var session = BrowserSession()
  let first = try session.activate("Work")
  let second = try session.activate("Docs")
  try session.close(first)
  let original = session
  try session.createWorkspace("test")
  let profiles = WindowPresentation(previous: original, next: session, effect: .none)
  #expect(profiles.update == [second])
  let reload = WindowPresentation(previous: session, next: session, effect: .reloadConfig)
  #expect(reload.update == [second])
  #expect(reload.create.isEmpty)
  #expect(reload.focus == nil)
}

@Test func aBlankTabRequestsTheAddressFieldOfItsOwnWindow() throws {
  try withNavigationSession { browser in
    try browser.execute(["browser.window.activate", "Docs"])
    let target = try #require(browser.session.windows.first?.id)
    let opened = try browser.execute(["browser.tab.new", "Docs"])
    #expect(opened.effect == .native(target, .address))
  }
}
