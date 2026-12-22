import Foundation
import HyprDictation
import HyprIPC
import HyprVoice
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct FieldLinkTests {
  let directory = Endpoint.desktop.directory(session: UUID())
  let field = ContextField()
  let access = DictationAccess()

  private func withLink(_ check: (VoiceLink, DictationService) async throws -> Void) async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let service = try field.serve(access, in: directory)
    defer { service.stop() }
    let link = try await VoiceLink.connect(
      directory: directory, rightOption: false, verify: { _ in true })
    defer { link.close() }
    try await check(link, service)
  }

  @Test func anExplicitContextRequestLeavesTheTicketValidForInsertion() async throws {
    try await withLink { link, _ in
      field.result = "A\n👋 " as CFString
      let target = try #require(await link.capture())
      let id = try #require(target.ticket)
      #expect(await link.matches(id))
      #expect(field.queries.isEmpty)
      #expect(await link.precedingText(id) == "A\n👋 ")
      #expect(await link.matches(id))
      #expect(await link.deliver("Done", to: id))
      #expect(field.queries == [NSRange(location: 0, length: 5)])
    }
  }

  @Test(arguments: [true, false])
  func slowFieldAccessDropsContextButKeepsTheInsertionTicket(duringRead: Bool) async throws {
    try await withLink { link, _ in
      let id = try #require(await link.capture()?.ticket)
      let slow = { [unowned field] in field.elapsed += .milliseconds(600) }
      if duringRead { field.onRead = slow } else { field.onMetadata = slow }
      #expect(await link.precedingText(id) == nil)
      #expect(field.queries.count == (duringRead ? 1 : 0))
      #expect(await link.matches(id))
      #expect(await link.deliver("Done", to: id))
    }
  }

  @Test func requestingConfirmationAndStatusNeverReadsFieldText() async throws {
    try await withLink { link, _ in
      let voice = runtime()
      voice.link = link
      voice.trusted = { false }
      try voice.execute(.start, remote: true)
      try await waitForVoice { voice.state.confirmation == .start || voice.state.failure != nil }
      try #require(voice.state.confirmation == .start)
      let status = try voice.execute(.status, remote: true)
      #expect(status["confirmationRequired"] as? Bool == true)
      #expect(voice.state.dictation.phase == .idle)
      try voice.execute(.cancel)
      #expect(field.queries.isEmpty)
    }
  }

  @Test(arguments: [true, false])
  func discardingOrCancellingDuringTheReadDropsTheReply(discard: Bool) async throws {
    try await withLink { link, _ in
      let id = try #require(await link.capture()?.ticket)
      let request = Task { @MainActor in await link.precedingText(id) }
      field.onRead = {
        if discard { link.discard() } else { request.cancel() }
      }
      #expect(await request.value == nil)
      #expect(field.queries.count == 1)
      #expect(await link.matches(id) == !discard)
    }
  }

  @Test(arguments: ["ticket", "permission", "bundle", "selection"])
  func theLastDesktopObservationMustStillAuthorizeTheReply(change: String) async throws {
    try await withLink { link, _ in
      let id = try #require(await link.capture()?.ticket)
      field.onRead = { [weak access, unowned field] in
        access?.current = { [weak access] in
          switch change {
          case "ticket": access?.discard()
          case "permission": field.trusted = false
          case "bundle": field.bundle = "other.app"
          default: field.selection = NSRange(location: 1, length: 0)
          }
          return field.target()
        }
      }
      #expect(await link.precedingText(id) == nil)
      #expect(field.queries.count == 1)
    }
  }

  @Test func aDesktopCancellationRejectsAnInFlightReply() async throws {
    try await withLink { link, service in
      let id = try #require(await link.capture()?.ticket)
      field.onRead = { [weak service] in service?.reset() }
      #expect(await link.precedingText(id) == nil)
      #expect(field.queries.count == 1)
    }
  }

  @Test func anExpiredEditorTicketCannotReadText() async throws {
    try await withLink { link, _ in
      let teams = TeamsFixture()
      teams.simulate(access.teams)
      access.teams.lifetime = .zero
      field.bundle = "com.microsoft.teams2"
      field.field = field.window
      field.window = teams.target().focus.window
      access.current = { [field] in teams.ready ? field.target() : teams.target() }
      let id = try #require(await link.capture()?.ticket)
      #expect(await link.precedingText(id) == nil)
      #expect(field.queries.isEmpty)
    }
  }

  @Test(arguments: [true, false])
  func aCancelledCaptureCannotArmAContextRead(discard: Bool) async throws {
    try await withLink { link, _ in
      let request = Task { @MainActor in await link.capture() }
      access.current = { [field] in
        if discard { link.discard() } else { request.cancel() }
        return field.target()
      }
      #expect(await request.value == nil)
      #expect(field.queries.isEmpty)
    }
  }
}
