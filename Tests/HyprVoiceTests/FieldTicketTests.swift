import Foundation
import HyprDictation
import HyprIPC
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct FieldTicketTests {
  let directory = Endpoint.desktop.directory(session: UUID())
  let field = ContextField()
  let access = DictationAccess()

  private func withTicket(
    resetDuringCapture: Bool = false,
    _ check: (LocalChannel, LegacyPacket.Ticket, DictationService) async throws -> Void
  ) async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let service = try field.serve(access, in: directory)
    defer { service.stop() }
    let client = try await LocalChannel.connect(directory: directory, verify: { _ in true })
    defer { client.close() }
    var lines = client.lines.makeAsyncIterator()
    client.send(#"{"configure":{"rightOption":false}}"#)
    #expect(await lines.next() == #"{"ready":{"_0":true}}"#)
    if resetDuringCapture {
      access.current = { [weak service, field] in
        service?.reset()
        return field.target()
      }
    }
    client.send(#"{"capture":{}}"#)
    if resetDuringCapture {
      #expect(await lines.next() == #"{"cancel":{}}"#)
      access.current = field.target
    }
    let line = try #require(await lines.next())
    let legacy = try JSONDecoder().decode(LegacyPacket.self, from: Data(line.utf8))
    guard case .target(let handle?) = legacy else {
      Issue.record("Missing ticket")
      return
    }
    #expect(handle.bundle == field.bundle)
    let packet = try #require(
      JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: [String: [String: Any]]])
    let ticket = try #require(packet["target"]?["_0"])
    #expect(ticket["supportsPrecedingText"] as? Bool == true)
    #expect(
      Set(ticket.keys) == ["id", "pid", "bundle", "name", "windowBounds", "supportsPrecedingText"])
    try await check(client, handle, service)
  }

  @Test func legacyVoiceCanUseANewTicketWithoutReceivingFieldText() async throws {
    try await withTicket { client, handle, _ in
      var lines = client.lines.makeAsyncIterator()
      client.send(#"{"check":{"_0":"\#(handle.id)"}}"#)
      #expect(await lines.next() == #"{"result":{"_0":true}}"#)
      client.send(#"{"insert":{"_0":"\#(handle.id)","_1":"Done"}}"#)
      #expect(await lines.next() == #"{"result":{"_0":true}}"#)
      #expect(field.queries.isEmpty)
    }
  }

  @Test func theDesktopRejectsForeignTicketsAndReplaysEvenOnThePrivateChannel() async throws {
    try await withTicket { (client, handle, _) async throws in
      var lines = client.lines.makeAsyncIterator()
      func request(_ id: UUID, _ bundle: String) async throws -> String? {
        client.send(#"{"precedingText":{"id":"\#(id)","bundle":"\#(bundle)"}}"#)
        let response = try #require(await lines.next(isolation: #isolation))
        let packet = try #require(
          JSONSerialization.jsonObject(with: Data(response.utf8)) as? [String: [String: String]])
        let body = try #require(packet["context"])
        #expect(body["id"] == id.uuidString && body["bundle"] == bundle)
        return body["text"]
      }

      #expect(try await request(UUID(), field.bundle) == nil)
      #expect(try await request(handle.id, "other.app") == nil)
      #expect(field.queries.isEmpty)
      #expect(try await request(handle.id, field.bundle) == "Hi 👋")
      #expect(try await request(handle.id, field.bundle) == nil)
      #expect(field.queries.count == 1)
      #expect(access.matches(handle.id))
    }
  }

  @Test(arguments: [true, false])
  func aDesktopResetImmediatelyRevokesAccessToFieldText(duringCapture: Bool) async throws {
    try await withTicket(resetDuringCapture: duringCapture) { client, ticket, service in
      var lines = client.lines.makeAsyncIterator()
      if !duringCapture {
        service.reset()
        #expect(await lines.next() == #"{"cancel":{}}"#)
      }
      client.send(#"{"precedingText":{"id":"\#(ticket.id)","bundle":"\#(ticket.bundle)"}}"#)
      let response = try #require(await lines.next())
      #expect(!response.contains(#""text":"#))
      #expect(field.queries.isEmpty)
    }
  }
}

private enum LegacyPacket: Decodable {
  case target(Ticket?)

  struct Ticket: Decodable {
    let id: UUID
    let pid: pid_t
    let name: String
    let bundle: String
    let anchor: CGRect?
    let windowBounds: CGRect?
  }
}
