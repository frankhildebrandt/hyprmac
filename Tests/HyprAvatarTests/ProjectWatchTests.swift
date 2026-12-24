import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC
import Synchronization
import Testing

@testable import HyprAvatarApp

/// Answers like GitHub. Without an answer it cannot be reached.
final class FakeGitHub: Sendable {
  private let state = Mutex<(answer: Data?, questions: Int)>((nil, 0))

  init(_ answer: Data? = nil) { self.answer = answer }

  var answer: Data? {
    get { state.withLock(\.answer) }
    set { state.withLock { $0.answer = newValue } }
  }
  var questions: Int { state.withLock(\.questions) }

  func ask(_ query: String) throws -> Data {
    try state.withLock {
      $0.questions += 1
      guard let answer = $0.answer else { throw CommandError("GitHub: offline") }
      return answer
    }
  }
}

/// The clock of a film starts here.
private let start = Date(timeIntervalSinceReferenceDate: 0)

@MainActor private final class Desk {
  let github: FakeGitHub
  let clock = FilmClock()
  var walls: [Message] = []
  private(set) var watch: ProjectWatch!

  init(_ answer: Data?) throws {
    github = FakeGitHub(answer)
    let github = github
    watch = ProjectWatch(
      try WatchPlan("tea", #"{"github":["octo/tea"]}"#), text: AppText(.en), clock: clock,
      github: { try github.ask($0) }, draw: { [weak self] in self?.walls.append($0) })
  }

  /// Let the next question come up and wait for its wall.
  func turn() async -> Bool {
    let count = walls.count
    guard clock.step() else { return false }
    return await eventually { self.walls.count > count }
  }

  var caption: String { ((walls.last?["card"] as? Message)?["text"] as? String) ?? "" }
  var focus: Int? { walls.last?["focus"] as? Int }
}

private func pull(
  _ number: Int, checks: String = "SUCCESS", reviews: [(String, Date)] = []
) -> String {
  GitHubFixture.pull(number, checks: checks, reviews: reviews, updated: start)
}

@MainActor @Test func theWallFollowsGitHubEveryMinute() async throws {
  let desk = try Desk(GitHubFixture.answer(open: [pull(1)]))
  desk.watch.start()
  #expect(await eventually { desk.walls.count == 1 })
  #expect(desk.caption.hasPrefix("As of ") && desk.focus == 0)
  #expect(await desk.turn())
  #expect(desk.clock.seconds == 60 && desk.github.questions == 2)
}

@MainActor @Test func theFigurePointsAtAFailedBuildOnlyOnce() async throws {
  let desk = try Desk(GitHubFixture.answer(open: [pull(1), pull(2)]))
  desk.watch.start()
  #expect(await eventually { desk.walls.count == 1 })
  desk.github.answer = GitHubFixture.answer(open: [pull(1, checks: "FAILURE"), pull(2)])
  #expect(await desk.turn())
  #expect(desk.focus == 2)
  #expect(await desk.turn())
  #expect(desk.focus == 0)
}

@MainActor @Test func theFigurePointsAtANewReview() async throws {
  let desk = try Desk(GitHubFixture.answer(open: [pull(1), pull(2)]))
  desk.watch.start()
  #expect(await eventually { desk.walls.count == 1 })
  desk.github.answer = GitHubFixture.answer(open: [pull(1), pull(2, reviews: [("ann", start)])])
  #expect(await desk.turn())
  #expect(desk.focus == 1)
}

/// What is already red at the first look is no news.
@MainActor @Test func theFirstLookBringsNoNews() async throws {
  let desk = try Desk(GitHubFixture.answer(open: [pull(1, checks: "FAILURE")]))
  desk.watch.start()
  #expect(await eventually { desk.walls.count == 1 })
  #expect(desk.focus == 0)
}

@MainActor @Test func anUnreachableServiceIsAskedLessAndLessOften() async throws {
  let desk = try Desk(GitHubFixture.answer(open: [pull(1)]))
  desk.watch.start()
  #expect(await eventually { desk.walls.count == 1 })
  desk.github.answer = nil
  var times: [Double] = []
  for _ in 1...7 {
    #expect(await desk.turn())
    times.append(desk.clock.seconds)
  }
  let pauses = zip(times.dropFirst(), times).map { $0 - $1 }
  #expect(pauses == [120, 240, 480, 900, 900, 900])
  #expect(desk.watch.status["error"] as? String == "GitHub: offline")
}

/// One lost answer happens. The time on the wall tells the truth anyway.
@MainActor @Test func theLastStateFadesAfterTheSecondFailure() async throws {
  let desk = try Desk(GitHubFixture.answer(open: [pull(1)]))
  desk.watch.start()
  #expect(await eventually { desk.walls.count == 1 })
  let caption = desk.caption
  desk.github.answer = nil
  #expect(await desk.turn())
  #expect(desk.caption == caption)
  #expect(await desk.turn())
  #expect(desk.caption == "No current data from GitHub · " + caption)
  desk.github.answer = GitHubFixture.answer(open: [pull(1)])
  #expect(await desk.turn())
  #expect(desk.caption.hasPrefix("As of ") && desk.watch.status["error"] == nil)
}

@MainActor @Test func withoutAnyAnswerTheWallSaysSo() async throws {
  let desk = try Desk(nil)
  desk.watch.start()
  #expect(await eventually { desk.walls.count == 1 })
  #expect(desk.caption == "No current data from GitHub")
}

@MainActor @Test func aStoppedWatchAsksAndDrawsNothing() async throws {
  let desk = try Desk(GitHubFixture.answer(open: [pull(1)]))
  desk.watch.start()
  desk.watch.stop()
  try await Task.sleep(for: .milliseconds(200))
  #expect(desk.walls.isEmpty && !desk.clock.step())
}
