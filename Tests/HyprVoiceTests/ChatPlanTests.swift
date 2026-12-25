import Foundation
import HyprVoice
import Testing

@MainActor final class PlanFixture {
  let mock: ChatFixture
  let directory = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
  var file: URL { directory.appending(component: "settings") }
  init() throws { mock = try ChatFixture() }
  func plan(send: (@MainActor (URLRequest) async throws -> ChatResponse)? = nil) -> ChatPlan {
    ChatPlan(
      service: ChatService(send: send ?? mock.send),
      storage: ChatStorage(file: file, secret: { Data(repeating: 1, count: 32) }), open: mock.open)
  }
  func clean() { try? FileManager.default.removeItem(at: directory) }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func differentRegistrationsHaveIndependentIdentitiesModelsAndRevocation() async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  let mock = fixture.mock
  let plan = fixture.plan()
  plan.restore()
  #expect(plan.active == nil)
  #expect(mock.paths.isEmpty)
  #expect(!FileManager.default.fileExists(atPath: fixture.file.path))
  await plan.signIn()
  let selected = try #require(plan.active)
  #expect(selected.id == "registered")
  #expect(plan.welcome)
  plan.welcome = false
  #expect(plan.models.map(\.slug) == ["first", "last"])
  let host = try #require(mock.authorize.first?["ext_agent_host_id"])
  #expect(host.hasPrefix("urn:uuid:"))
  #expect(UUID(uuidString: String(host.dropFirst(9))) != nil)
  mock.client = "second"
  mock.subject = "second-person"
  await plan.signIn()
  #expect(plan.accounts.count == 2)
  #expect(plan.active?.id == "second")
  #expect(plan.accounts.first?.identity.email == plan.active?.identity.email)
  #expect(Set(plan.accounts.map(\.label)).count == 2)
  #expect(mock.authorize.last?["ext_agent_host_id"] == host)
  mock.client = "registered"
  mock.subject = "mismatch"
  await plan.signIn(existing: selected)
  #expect(plan.active?.id == "second")
  #expect(plan.failure == .signIn)
  let restart = fixture.plan()
  let requests = mock.paths
  restart.restore()
  #expect(restart.active?.identity.subject == "second-person")
  #expect(mock.paths == requests)
  await restart.signOut()
  #expect(mock.body.last?["client_id"] == "second")
  #expect(mock.body.last?["token_type_hint"] == "refresh_token")
  #expect(restart.active == nil)
  #expect(restart.accounts.count == 2)
  #expect(restart.accounts[0].canUsePlan)
  #expect(!restart.accounts[1].canUsePlan)
  mock.subject = "person"
  await restart.signIn(existing: selected)
  #expect(restart.active?.id == selected.id)
  #expect(!restart.welcome)
  #expect(mock.authorize.last?["client_id"] == "registered")
  #expect(mock.authorize.last?["ext_agent_host_id"] == host)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func rotatingAccessIsSavedBeforeUseAndRevokedEvenAfterAUsageLimit() async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  let mock = fixture.mock
  mock.expires = 1
  let plan = fixture.plan()
  await plan.signIn()
  let correct = try #require(plan.rewriter("Correct", model: "last"))
  let text = try await correct("Hallo", { true })
  #expect(text == "Hallo Welt!")
  let calls = mock.body.filter { $0["grant_type"] == "refresh_token" }
  #expect(calls.count == 1)
  #expect(calls.first?["refresh_token"] == "refresh")
  #expect(calls.first?["scope"] == nil)
  #expect(calls.first?["client_id"] == "registered")
  let restart = fixture.plan()
  restart.restore()
  mock.status = 429
  let result = try #require(restart.rewriter("Correct", model: nil))
  await #expect(throws: ChatFailure.limit) { try await result("Hello", { true }) }
  #expect(restart.failure == .limit)
  #expect(restart.rewriter("Correct", model: nil) == nil)
  #expect(mock.paths.filter { $0 == "/v1/responses" }.count == 2)
  mock.status = 503
  await restart.signOut()
  #expect(mock.body.last?["token"] == "new-refresh")
  #expect(mock.paths.filter { $0.hasSuffix("/revoke") }.count == 2)
  #expect(restart.failure == .unconfirmedRevocation)
  let afterSignOut = fixture.plan()
  afterSignOut.restore()
  #expect(afterSignOut.active == nil)
  #expect(!afterSignOut.accounts[0].canUsePlan)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aNewLoginCannotReceiveADictationBoundToAnOldSession() async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  let mock = fixture.mock
  let plan = fixture.plan()
  await plan.signIn()
  let correct = try #require(plan.rewriter("Correct", model: nil))
  await #expect(throws: CancellationError.self) { try await correct("Hello", { false }) }
  await plan.signOut()
  await plan.signIn()
  await #expect(throws: CancellationError.self) { try await correct("Hello", { true }) }
  #expect(!mock.paths.contains("/v1/responses"))
}

@Test(.timeLimit(.minutes(1))) @MainActor
func signInWithNoVisibleModelKeepsDictationLocal() async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  let plan = fixture.plan()
  fixture.mock.models = Data(#"{"models":[]}"#.utf8)
  await plan.signIn()
  #expect(plan.active?.canUsePlan == true)
  #expect(plan.models.isEmpty)
  #expect(plan.failure == .unavailable)
  #expect(plan.rewriter("Correct", model: nil) == nil)
  #expect(!fixture.mock.paths.contains("/v1/responses"))
}

@Test(.timeLimit(.minutes(1))) @MainActor
func signingOutRevokesTheTokenEvenIfDiscoveryIsUnreachable() async throws {
  let fixture = try PlanFixture()
  defer { fixture.clean() }
  await fixture.plan().signIn()
  let plan = fixture.plan { request in
    if request.url?.path == "/.well-known/openid-configuration" { throw URLError(.timedOut) }
    return try await fixture.mock.send(request)
  }
  plan.restore()
  await plan.signOut()
  #expect(fixture.mock.paths.last == "/api/accounts/oauth/revoke")
  #expect(fixture.mock.body.last?["token"] == "refresh")
  #expect(plan.failure == nil)
}
