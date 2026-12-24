import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let config = #"watch("tea", { github = { "octo/tea" } })"#

/// A stage that has watched the project long enough to show its wall.
@MainActor private func watching() async throws -> RuntimeFixture {
  let answer = GitHubFixture.answer(open: [GitHubFixture.pull(1), GitHubFixture.pull(2)])
  let fixture = try RuntimeFixture(config: config, github: FakeService(answer))
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.watch", "tea"])
  try #require(await eventually { fixture.wall != nil })
  return fixture
}

extension RuntimeFixture {
  fileprivate var display: Display? { shown.last?.display }
  fileprivate var wall: Card.Board? { display?.card?.board }

  fileprivate func status() throws -> Message { try runtime.execute(["avatar.status"]) }
}

@MainActor @Test func aWatchedProjectGetsItsWall() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  #expect(fixture.wall?.entries.map(\.text) == ["#2 Pull 2", "#1 Pull 1"])
  #expect(fixture.display?.size == .large)
  let status = try fixture.status()
  #expect((status["watch"] as? Message)?["project"] as? String == "tea")
  let sources = (status["watch"] as? Message)?["sources"] as? Message
  #expect((sources?["github"] as? Message)?["updated"] is String)
  #expect(status["watches"] as? [String] == ["tea"])
}

@MainActor @Test func offTakesTheWallAway() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.watch", "off"])
  #expect(fixture.display == nil)
  #expect(try fixture.status()["watch"] == nil)
}

@MainActor @Test func choosingTheSameProjectAgainChangesNothing() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.watch", "tea"])
  #expect(fixture.wall != nil && fixture.github.questions == 1)
}

/// Whoever closes the wall does not want it back a minute later.
@MainActor @Test func closingTheWallEndsWatching() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.display.remove"])
  #expect(try fixture.status()["watch"] == nil)
}

@MainActor @Test func anotherDisplayStaysAndTheWallWaits() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.display.set", #"{"card":{"title":"Tea time"}}"#])
  fixture.runtime.hang(["card": ["title": "tea"]])
  #expect(fixture.display?.card?.title == "Tea time")
  try fixture.runtime.execute(["avatar.watch", "off"])
  #expect(fixture.display?.card?.title == "Tea time")
}

@MainActor @Test func theWallReturnsWhenThePlaceIsFree() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  try fixture.runtime.execute([
    "avatar.deck.open", #"{"slides":[{"say":"Only words."},{"card":{"title":"Talk"}}]}"#,
  ])
  fixture.runtime.hang(["card": ["title": "tea"]])
  #expect(fixture.display == nil)
  try fixture.runtime.execute(["avatar.deck.close"])
  fixture.runtime.hang(["card": ["title": "tea"]])
  #expect(fixture.display?.card?.title == "tea")
}

/// The first look after a restart shows new data and never the old wall.
@MainActor @Test func afterARestartTheProjectIsWatchedAnew() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  fixture.github.answer = nil
  fixture.shown = []
  fixture.restart()
  try fixture.runtime.start()
  #expect(fixture.shown.first?.display == nil)
  #expect(await eventually { fixture.display != nil })
  #expect(fixture.wall == nil && fixture.display?.card?.text == "No current data from GitHub")
}

@MainActor @Test func aProjectThatLeavesTheConfigurationIsNoLongerWatched() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  try fixture.write(#"watch("cup", { github = { "octo/cup" } })"#)
  try fixture.runtime.execute(["avatar.reload"])
  #expect(fixture.display == nil)
  #expect(try fixture.status()["watch"] == nil)
}

@MainActor @Test func resettingTheSceneEndsWatching() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.scene.reset"])
  #expect(fixture.display == nil)
  #expect(try fixture.status()["watch"] == nil)
}

@MainActor @Test func onlyConfiguredProjectsCanBeWatched() throws {
  let fixture = try RuntimeFixture(config: config)
  defer { fixture.close() }
  try fixture.runtime.start()
  let error = #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.watch", "cup"])
  }
  #expect(error?.message.contains("tea") == true)
}

/// Without a watch nobody asks GitHub.
@MainActor @Test func theConfigurationAloneStartsNothing() async throws {
  let fixture = try RuntimeFixture(config: config)
  defer { fixture.close() }
  try fixture.runtime.start()
  try await Task.sleep(for: .milliseconds(100))
  #expect(fixture.github.questions == 0)
}

@MainActor @Test func theRecapIsATalkAboutTheWatchedProject() async throws {
  let fixture = try await watching()
  defer { fixture.close() }
  try fixture.runtime.execute(["avatar.recap"])
  #expect(await eventually { fixture.shown.last?.deck != nil })
  #expect(fixture.display?.card?.title == "tea" && fixture.shown.last?.speech != nil)
  #expect(try fixture.status()["watch"] != nil)
}

@MainActor @Test func theRecapNeedsAWatchedProject() throws {
  let fixture = try RuntimeFixture(config: config)
  defer { fixture.close() }
  try fixture.runtime.start()
  let error = #expect(throws: CommandError.self) { try fixture.runtime.execute(["avatar.recap"]) }
  #expect(error?.message.contains("avatar.watch") == true)
}
