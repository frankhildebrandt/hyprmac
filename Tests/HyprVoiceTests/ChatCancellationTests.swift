import Foundation
import HyprVoice
import Testing

/// Answers like the fixture, but holds one route until the task is cancelled, as URLSession does.
@MainActor private final class HeldRoute {
  private let mock: ChatFixture
  var path: String?
  /// A token request outlives the cancelled task, so it still gets its answer.
  var reply: (@MainActor (URLRequest) async throws -> ChatResponse)?
  private var answer: CheckedContinuation<Void, Never>?
  private(set) var waiting = false

  init(_ mock: ChatFixture) { self.mock = mock }

  func send(_ request: URLRequest) async throws -> ChatResponse {
    guard let path, request.url?.path == path else { return try await mock.send(request) }
    waiting = true
    if let reply {
      await withCheckedContinuation { answer = $0 }
      return try await reply(request)
    }
    try? await Task.sleep(for: .seconds(50))
    throw URLError(.cancelled)
  }

  /// The time limit of the test ends the wait if the request never comes.
  func cancel(_ task: Task<Void, Never>) async throws {
    defer { task.cancel() }
    while !waiting {
      try Task.checkCancellation()
      await Task.yield()
    }
    task.cancel()
    answer?.resume()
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
  try await route.cancel(Task { await plan.refreshCatalog() })
  #expect(plan.failure == nil)
  let correct = try #require(plan.rewriter("Correct", model: nil))
  #expect(try await correct("Hallo", { true }) == "Hallo Welt!")
}

@Test(
  .timeLimit(.minutes(1)),
  arguments: ["/.well-known/openid-configuration", "/.well-known/jwks.json", "/v1/models"])
@MainActor func cancellingASignInNeverLooksLikeAnOutage(during path: String) async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  let route = HeldRoute(fixture.mock)
  let plan = fixture.plan(send: route.send)
  await plan.signIn()
  route.path = path
  fixture.mock.client = "second"
  try await route.cancel(Task { await plan.signIn() })
  #expect(plan.failure == nil)
  #expect(plan.active?.id == (path == "/v1/models" ? "second" : "registered"))
  #expect(plan.rewriter("Correct", model: nil) != nil)
}

@Test(.timeLimit(.minutes(1)), arguments: [ChatFailure.signIn, .storage]) @MainActor
func leavingThePageKeepsAFinalErrorOfTheTokenRenewal(_ failure: ChatFailure) async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  fixture.mock.expires = 1
  await fixture.plan().signIn()
  let route = HeldRoute(fixture.mock)
  let plan = fixture.plan(send: route.send)
  plan.restore()
  route.path = "/api/accounts/oauth/token"
  route.reply = { request in
    if failure == .signIn { return ChatResponse(Data("{}".utf8), status: 400) }
    // A file in place of the folder makes the next save fail.
    try FileManager.default.removeItem(at: fixture.directory)
    try Data().write(to: fixture.directory)
    return try await fixture.mock.send(request)
  }
  try await route.cancel(Task { await plan.refreshCatalog() })
  #expect(plan.failure == failure)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aRejectedSignInAfterItsCancellationKeepsTheActiveAccountUsable() async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  let route = HeldRoute(fixture.mock)
  let plan = fixture.plan(send: route.send)
  await plan.signIn()
  route.path = "/api/accounts/oauth/token"
  route.reply = { _ in ChatResponse(Data("{}".utf8), status: 400) }
  fixture.mock.client = "second"
  try await route.cancel(Task { await plan.signIn() })
  #expect(plan.failure == nil)
  #expect(plan.active?.id == "registered")
  #expect(plan.rewriter("Correct", model: nil) != nil)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func leavingThePageStillExplainsARenewalWithFewerPermissions() async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  fixture.mock.expires = 1
  await fixture.plan().signIn()
  let route = HeldRoute(fixture.mock)
  let plan = fixture.plan(send: route.send)
  plan.restore()
  route.path = "/api/accounts/oauth/token"
  route.reply = { _ in
    let tokens =
      #"{"access_token":"new","refresh_token":"new","token_type":"Bearer","expires_in":3600,"scope":"openid email"}"#
    return ChatResponse(Data(tokens.utf8))
  }
  try await route.cancel(Task { await plan.refreshCatalog() })
  #expect(plan.active?.canUsePlan == false)
  #expect(plan.failure == .permission)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func cancellingASignOutStillFinishesTheRevocation() async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  await fixture.plan().signIn()
  let route = HeldRoute(fixture.mock)
  let plan = fixture.plan(send: route.send)
  plan.restore()
  route.path = "/api/accounts/oauth/revoke"
  route.reply = { _ in
    #expect(!Task.isCancelled)
    return ChatResponse(Data())
  }
  try await route.cancel(Task { await plan.signOut() })
  #expect(plan.active == nil)
  #expect(plan.failure == nil)
}
