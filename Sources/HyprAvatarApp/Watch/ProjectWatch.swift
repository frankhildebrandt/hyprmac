import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

/// Asks about one project again and again and draws its wall. It only reads.
@MainActor final class ProjectWatch {
  typealias GitHub = @Sendable (String) throws -> Data

  private static let pause = 60.0
  private static let longestPause = 900.0

  let plan: WatchPlan
  private let wall: ProjectWall
  private let clock: any StageClock
  private let github: GitHub
  private let draw: (Message) -> Void
  /// The last answer and its time.
  private var last: (report: WorkReport, taken: Date)?
  /// So many questions in a row had no answer.
  private var failures = 0
  private var failure: String?
  private var isRunning = false

  init(
    _ plan: WatchPlan, text: AppText, clock: any StageClock, github: @escaping GitHub,
    draw: @escaping (Message) -> Void
  ) {
    self.plan = plan
    wall = ProjectWall(project: plan.name, text: text)
    self.clock = clock
    self.github = github
    self.draw = draw
  }

  func start() {
    isRunning = true
    ask()
  }

  func stop() {
    isRunning = false
    clock.cancel("watch")
  }

  /// Which project it is, how old its news is and why there is no newer one.
  var status: Message {
    var status: Message = ["project": plan.name]
    status["updated"] = last?.taken.ISO8601Format()
    status["error"] = failure
    return status
  }

  private func ask() {
    let (query, github, now) = (GitHubQuery.text(for: plan), github, clock.now)
    DispatchQueue.global(qos: .utility).async { [weak self] in
      let answer = Result { try GitHubAnswer(github(query)).report(now: now) }
      DispatchQueue.main.async { self?.arrive(answer) }
    }
  }

  private func arrive(_ answer: Result<WorkReport, any Error>) {
    guard isRunning else { return }
    var news: String?
    switch answer {
    case .success(let report):
      news = last.flatMap { report.news(since: $0.report) }
      last = (report, clock.now)
      (failures, failure) = (0, nil)
    case .failure(let error):
      failures += 1
      failure = error.localizedDescription
    }
    let pause = min(Self.pause * pow(2, Double(failures)), Self.longestPause)
    clock.set("watch", after: pause) { [weak self] in self?.ask() }
    draw(display(news))
  }

  /// One lost answer happens. The time on the wall tells the truth anyway.
  private func display(_ news: String?) -> Message {
    guard let last else { return wall.unknown }
    return wall.display(
      last.report, taken: last.taken, now: clock.now, isStale: failures > 1, news: news)
  }
}
