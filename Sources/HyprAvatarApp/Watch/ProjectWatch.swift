import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

/// Asks about one project again and again and draws its wall. It only reads.
@MainActor final class ProjectWatch {
  let plan: WatchPlan
  private let wall: ProjectWall
  private let clock: any StageClock
  private let service: WorkSource.Service
  private let draw: (Message) -> Void
  private var feeds: [WorkSource: WorkFeed]
  /// These services still owe an answer.
  private var asked: Set<WorkSource> = []
  private var isRunning = false

  init(
    _ plan: WatchPlan, text: AppText, clock: any StageClock,
    service: @escaping WorkSource.Service, draw: @escaping (Message) -> Void
  ) {
    self.plan = plan
    wall = ProjectWall(project: plan.name, text: text)
    self.clock = clock
    self.service = service
    self.draw = draw
    let used = WorkSource.allCases.filter { $0.question(for: plan) != nil }
    feeds = Dictionary(uniqueKeysWithValues: used.map { ($0, WorkFeed()) })
  }

  func start() {
    isRunning = true
    ask()
  }

  func stop() {
    isRunning = false
    clock.cancel("watch")
  }

  /// Which project it is and what is known about every service.
  var status: Message {
    let sources = feeds.map { ($0.key.rawValue.lowercased(), $0.value.status) }
    return ["project": plan.name, "sources": Dictionary(uniqueKeysWithValues: sources)]
  }

  /// The fields of avatar.deck.open for a talk about the last day.
  func recap() throws -> Message {
    guard let recap = WorkRecap(wall).deck(feeds, now: clock.now) else {
      throw CommandError("There is no answer about the project yet. Try again in a moment.")
    }
    return recap
  }

  /// Ask every service whose pause is over. A timer may be early by a moment.
  private func ask() {
    let (plan, service, now) = (plan, service, clock.now)
    asked = Set(feeds.filter { $0.value.due < now + 1 }.keys)
    for source in asked {
      guard let question = source.question(for: plan) else { continue }
      DispatchQueue.global(qos: .utility).async { [weak self] in
        let answer = Result {
          try source.report(service(source, question), for: plan, now: now)
        }
        DispatchQueue.main.async { self?.arrive(answer, from: source, asked: now) }
      }
    }
  }

  /// The wall waits for all answers, so that it changes only once.
  private func arrive(
    _ answer: Result<WorkReport, any Error>, from source: WorkSource, asked now: Date
  ) {
    guard isRunning else { return }
    feeds[source]?.arrive(answer, asked: now)
    asked.remove(source)
    guard asked.isEmpty, let due = feeds.values.map(\.due).min() else { return }
    clock.set("watch", after: max(due.timeIntervalSince(clock.now), 1)) { [weak self] in
      self?.ask()
    }
    draw(wall.display(feeds, now: clock.now))
  }
}
