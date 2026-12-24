import Foundation
import HyprVoice
import Testing

/// Answers like the fixture, but holds one route until the task is cancelled, as URLSession does.
@MainActor private final class HeldRoute {
  private let mock: ChatFixture
  var path: String?
  private(set) var waiting = false

  init(_ mock: ChatFixture) { self.mock = mock }

  func send(_ request: URLRequest) async throws -> ChatResponse {
    guard let path, request.url?.path == path else { return try await mock.send(request) }
    waiting = true
    try? await Task.sleep(for: .seconds(50))
    throw URLError(.cancelled)
  }

  func cancel(_ task: Task<Void, Never>) async {
    while !waiting { await Task.yield() }
    task.cancel()
    await task.value
    path = nil
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func leavingThePageWhileModelsLoadKeepsTextCorrectionAvailable() async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  await fixture.plan().signIn()
  let route = HeldRoute(fixture.mock)
  let plan = fixture.plan(send: route.send)
  plan.restore()
  route.path = "/v1/models"
  await route.cancel(Task { await plan.refreshCatalog() })
  #expect(plan.failure == nil)
  let correct = try #require(plan.proofreader(model: nil))
  #expect(try await correct("Hallo", { true }) == "Hallo Welt!")
}
