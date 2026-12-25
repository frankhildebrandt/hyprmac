import Foundation
import HyprDictation
import HyprIPC
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct FieldWireTests {
  let directory = Endpoint.desktop.directory(session: UUID())
  let id = UUID()

  private func withLink(
    pid: pid_t = 77, bundle: String = "old.app",
    capability: String = #","supportsPrecedingText":true"#,
    reply: @escaping @MainActor (String) -> String?,
    check: (VoiceLink) async throws -> Void
  ) async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let verify: LocalChannel.Check = { _ in true }
    let server = try LocalChannel.listen(directory: directory, verify: verify) { channel in
      Task { @MainActor in
        var captured = false
        for await line in channel.lines {
          switch line {
          case #"{"configure":{"rightOption":false}}"#: channel.send(#"{"ready":{"_0":true}}"#)
          case #"{"capture":{}}"#:
            if captured {
              channel.send(#"{"target":{}}"#)
              continue
            }
            captured = true
            channel.send(
              """
              {"target":{"_0":{"id":"\(id)","pid":\(pid),"name":"Old","bundle":"\(bundle)"\(capability)}}}
              """)
          case #"{"check":{"_0":"\#(id)"}}"#: channel.send(#"{"result":{"_0":true}}"#)
          default:
            guard let response = reply(line) else { return channel.close() }
            channel.send(response)
          }
        }
      }
    }
    defer { server.stop() }
    let link = try await VoiceLink.connect(directory: directory, rightOption: false, verify: verify)
    defer { link.close() }
    let handle = try #require(await link.capture())
    #expect(handle.ticket == id)
    try await check(link)
  }

  @Test(arguments: [true, false])
  func anIncompleteAppIdentityCannotAuthorizeARequest(missingBundle: Bool) async throws {
    try await withLink(pid: missingBundle ? 77 : 0, bundle: missingBundle ? "" : "old.app") { _ in
      Issue.record("Voice requested text without an app identity")
      return nil
    } check: { link in
      #expect(await link.precedingText(id) == nil)
      #expect(await link.matches(id))
    }
  }

  @Test(arguments: ["", #","supportsPrecedingText":false"#])
  func olderDesktopsNeverReceiveAnUnknownRequest(capability: String) async throws {
    try await withLink(capability: capability) { line in
      let packet =
        try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: [String: String]]
      #expect(packet == ["insert": ["_0": id.uuidString, "_1": "Done"]])
      return #"{"result":{"_0":true}}"#
    } check: { link in
      #expect(await link.precedingText(id) == nil)
      #expect(await link.matches(id))
      #expect(await link.deliver("Done", to: id))
    }
  }

  @Test(arguments: [true, false])
  func theReplyMustIdentifyTheCapturedTicketAndApp(wrongBundle: Bool) async throws {
    try await withLink { line in
      let request =
        try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: [String: String]]
      #expect(request == ["precedingText": ["id": id.uuidString, "bundle": "old.app"]])
      let ticket = wrongBundle ? id : UUID()
      let bundle = wrongBundle ? "other.app" : "old.app"
      return #"{"context":{"id":"\#(ticket)","bundle":"\#(bundle)","text":"Wrong"}}"#
    } check: { link in
      #expect(await link.precedingText(id) == nil)
      #expect(await link.matches(id))
    }
  }

  @Test(arguments: ["", " ", #"x\u0000y"#, String(repeating: "👋", count: 251)])
  func aPrivateReplyMustAlsoBeSafeBoundedAndNonempty(reply: String) async throws {
    try await withLink { _ in
      #"{"context":{"id":"\#(id)","bundle":"old.app","text":"\#(reply)"}}"#
    } check: { link in
      #expect(await link.precedingText(id) == nil)
      #expect(await link.matches(id))
    }
  }

  @Test(arguments: [true, false])
  func voiceSendsOnlyOneRequestPerAvailableTicket(succeeds: Bool) async throws {
    var requests = 0
    try await withLink { _ in
      requests += 1
      let value = succeeds ? #","text":"Local""# : ""
      return #"{"context":{"id":"\#(id)","bundle":"old.app"\#(value)}}"#
    } check: { link in
      #expect(await link.precedingText(UUID()) == nil)
      #expect(await link.precedingText(id) == (succeeds ? "Local" : nil))
      #expect(await link.precedingText(id) == nil)
      #expect(requests == 1)
    }
  }

  @Test func insertionExpiresUnusedReadPermission() async throws {
    try await withLink { line in
      guard line.hasPrefix(#"{"insert":"#) else {
        Issue.record("Voice requested text for a consumed ticket")
        return nil
      }
      return #"{"result":{"_0":true}}"#
    } check: { link in
      #expect(await link.deliver("Done", to: id))
      #expect(await link.precedingText(id) == nil)
    }
  }

  @Test func aFailedRecaptureInvalidatesThePreviousCapability() async throws {
    try await withLink { _ in
      Issue.record("Voice attempted to reuse a previous ticket")
      return nil
    } check: { link in
      #expect(await link.capture() == nil)
      #expect(await link.precedingText(id) == nil)
    }
  }

  @Test func theModeKeyIsRequestedAndReportedOverTheLink() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let verify: LocalChannel.Check = { _ in true }
    let server = try LocalChannel.listen(directory: directory, verify: verify) { channel in
      Task { @MainActor in
        for await line in channel.lines {
          let packet =
            try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: [String: Bool]]
          guard packet == ["configure": ["rightOption": true, "modes": true]] else {
            return channel.close()
          }
          channel.send(#"{"ready":{"_0":true}}"#)
          channel.send(#"{"mode":{}}"#)
        }
      }
    }
    defer { server.stop() }
    let link = try await VoiceLink.connect(
      directory: directory, rightOption: true, modes: true, verify: verify)
    defer { link.close() }
    var received: [VoiceCommand] = []
    link.action = { received.append($0) }
    while received.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
    #expect(received == [.mode])
  }
}
