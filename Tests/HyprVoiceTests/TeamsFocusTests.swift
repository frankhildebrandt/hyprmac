import ApplicationServices
import Foundation
import HyprDictation
import Testing

@Test(arguments: [true, false]) @MainActor
func teamsPreservesTheOriginalWebViewSettingWhenItFollowsTheHost(readable: Bool) async {
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.readableWeb = readable
  teams.webEnhanced = true
  teams.followsHostOnReset = true
  teams.simulate(desktop.teams)
  desktop.trusted = { true }
  desktop.current = teams.target
  let ticket = await desktop.capture()
  #expect((ticket != nil) == readable)
  desktop.discard()
  #expect(teams.webEnhanced)
  #expect(teams.changes == (readable ? [true, false] : []))
}

@Test @MainActor
func teamsVerifiesRestorationWhenTheHostRejectsItsFirstReset() async throws {
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.ignoreFirstRestore = true
  teams.simulate(desktop.teams)
  desktop.trusted = { true }
  desktop.current = teams.target
  _ = try #require(await desktop.capture())
  desktop.discard()
  #expect(!teams.enhanced && !teams.webEnhanced)
  #expect(teams.changes == [true, false, false])
  #expect(teams.webChanges == [false])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func desktopRecoversTheMissingTeamsFieldUntilTheEditorConsumesThePaste() async throws {
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.simulate(desktop.teams)
  desktop.current = teams.target
  desktop.trusted = { true }
  desktop.insert = { target, _ in
    #expect(target.focus.matches(teams.target().focus))
    #expect(teams.enhanced && teams.webEnhanced)
    return true
  }
  let ticket = await desktop.capture()
  let id = try #require(ticket?.id)
  #expect(desktop.matches(id))
  #expect(await desktop.deliver("Hallo", id: id))
  #expect(teams.changes == [true, false])
  #expect(teams.webChanges == [false])
  #expect(!teams.enhanced && !teams.webEnhanced)
  #expect(!desktop.matches(id))
}

@Test(.timeLimit(.minutes(1))) @MainActor
func desktopWaitsForTheEmbeddedEditorAndLeavesExistingAccessibilityOn() async throws {
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.webEnhanced = true
  teams.simulate(desktop.teams)
  desktop.trusted = { true }
  var checks = 0
  desktop.current = {
    if teams.enhanced {
      checks += 1
      teams.ready = checks >= 3
    }
    return teams.target()
  }
  let ticket = await desktop.capture()
  #expect(ticket != nil)
  desktop.discard()
  #expect(teams.changes == [true, false])
  #expect(teams.webEnhanced)
  #expect(teams.webChanges.isEmpty)
}

@Test(arguments: ["ready", "secure", "missingWindow", "otherApp"]) @MainActor
func onlyAMissingTeamsEditorCanRequestExtraAccess(scenario: String) async {
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.ready = scenario == "ready"
  desktop.teams.controls = { _ in
    Issue.record("No Teams settings should be accessed")
    return []
  }
  desktop.trusted = { true }
  desktop.current = {
    let target = teams.target()
    let focus = Focus(
      pid: teams.pid, window: scenario == "missingWindow" ? nil : target.focus.window,
      field: target.focus.field, selection: target.focus.selection, secure: scenario == "secure")
    return Target(
      name: target.name, bundle: scenario == "otherApp" ? "example.app" : target.bundle,
      focus: focus, anchor: nil)
  }
  let ticket = await desktop.capture()
  #expect((ticket != nil) == (scenario == "ready"))
  desktop.discard()
}

@Test(
  .timeLimit(.minutes(1)),
  arguments: ["window", "pid", "bundle", "secure", "missingCaret", "nonEditor"])
@MainActor func teamsCannotMoveTheRequestToAnotherWindowOrAnUnverifiableField(change: String) async
{
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.simulate(desktop.teams)
  desktop.teams.isEditor = { _ in change != "nonEditor" }
  desktop.trusted = { true }
  desktop.current = {
    let candidate = teams.target()
    guard teams.ready else { return candidate }
    let previous = candidate.focus
    let changed = Focus(
      pid: change == "pid" ? 129000 : previous.pid,
      window: change == "window" ? AXUIElementCreateApplication(129001) : previous.window,
      field: previous.field, selection: change == "missingCaret" ? nil : previous.selection,
      secure: change == "secure")
    return Target(
      name: "Chat", bundle: change == "bundle" ? "another.app" : candidate.bundle,
      focus: changed, anchor: nil)
  }
  let ticket = await desktop.capture()
  #expect(ticket == nil)
  #expect(teams.changes == [true, false])
  #expect(teams.webChanges == [false])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func anUnansweredTeamsRequestCannotKeepAccessibilityEnabledPastItsLifetime() async throws {
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.simulate(desktop.teams)
  desktop.teams.lifetime = .milliseconds(5)
  desktop.trusted = { true }
  desktop.current = teams.target
  let ticket = try #require(await desktop.capture())
  try await waitForVoice { !teams.enhanced && !teams.webEnhanced }
  #expect(!desktop.matches(ticket.id))
  #expect(!teams.enhanced && !teams.webEnhanced)
  desktop.discard()
  #expect(teams.changes == [true, false])
}

@Test @MainActor
func aLatePasteMustNotUndoTheTeamsSettingsOfTheNextCapture() async throws {
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.simulate(desktop.teams)
  desktop.trusted = { true }
  desktop.current = teams.target
  let ticket = try #require(await desktop.capture())
  var newer: FieldTicket?
  desktop.insert = { _, _ in
    desktop.discard()
    teams.ready = false
    newer = await desktop.capture()
    return false
  }
  #expect(!(await desktop.deliver("Hallo", id: ticket.id)))
  let current = try #require(newer)
  #expect(desktop.matches(current.id))
  #expect(teams.enhanced && teams.webEnhanced)
  desktop.discard()
  #expect(!teams.enhanced && !teams.webEnhanced)
}
