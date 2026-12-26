import AppKit
import HyprDictation
import HyprIPC
import HyprVoice
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct LinkedDiagnosticTests {
  let field = ContextField()
  let access = DictationAccess()

  private func connect(_ voice: VoiceRuntime) async throws -> DesktopLink {
    access.current = field.target
    access.trusted = { true }
    access.reachable = { _ in false }
    let desk = try await DesktopLink(access)
    voice.trusted = { false }
    voice.attach(desk.link, disconnected: {})
    voice.target = {
      Issue.record("Voice accessed the field directly")
      return nil
    }
    return desk
  }

  @Test func aMissingDesktopFieldIsDiagnosedBeforeRecording() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    field.field = nil
    let desk = try await connect(log.voice)
    defer { desk.close() }
    try log.voice.hold(.start)
    try await waitForVoice { log.voice.state.failure != nil }
    let entry = try log.one()
    #expect(entry["access"] as? String == "hyprMac")
    #expect(entry["failure"] as? String == "noTarget")
    let details = try #require(entry["field"] as? [String: Any])
    #expect(details["bundle"] as? String == field.bundle)
    #expect(details["focus"] as? String == "missingField")
  }

  @Test func theDesktopReportsContextAndDeliveryInOneRecordWithoutTheTicket() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let desk = try await connect(log.voice)
    defer { desk.close() }
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    log.voice.settings = try config("app('example.editor', {model='openai', context='cloud'})")
    log.voice.cloudKey = { _ in "secret-key" }
    log.voice.cloudSend = { _ in (Data(#"{"text":"Private message"}"#.utf8), 200) }
    access.insert = { [field] target, text in
      await Paste.intoEditor(
        text, on: board, original: target.focus, current: { field.target().focus },
        diagnostics: target.diagnostics, press: { .invalidUIElement }, shortcut: { false })
    }
    try log.voice.hold(.start)
    try await waitForVoice { log.voice.state.dictation.phase == .listening }
    let id = try #require(log.voice.state.target?.ticket)
    try await log.finish()
    let entry = try log.one()
    let details = try #require(entry["field"] as? [String: Any])
    #expect(entry["outcome"] as? String == "copyOffered")
    #expect(details["role"] as? String == "AXTextArea")
    #expect(details["context"] as? String == "read")
    #expect(details["method"] as? String == "menu")
    #expect(details["issue"] as? String == "menuRejected")
    #expect(details["axError"] as? Int32 == AXError.invalidUIElement.rawValue)
    #expect(field.queries.count == 1)
    let json = try String(contentsOf: log.file, encoding: .utf8)
    for secret in [id.uuidString, "Hi 👋", "secret-key", "Private message"] {
      #expect(!json.contains(secret))
    }
  }

  @Test func aLostDesktopSelectionBlocksUploadAndExplainsTheRefusal() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let desk = try await connect(log.voice)
    defer { desk.close() }
    log.voice.settings = try config("option('model', 'openai')")
    log.voice.cloudKey = { _ in "secret-key" }
    log.voice.cloudSend = { _ in
      Issue.record("Unexpected upload")
      return (Data(), 403)
    }
    try log.voice.hold(.start)
    try await waitForVoice { log.voice.state.dictation.phase == .listening }
    field.selection = nil
    try await log.finish()
    let entry = try log.one()
    #expect(entry["failure"] as? String == "noTarget")
    #expect((entry["field"] as? [String: Any])?["focus"] as? String == "selectionChanged")
  }

  @Test(arguments: [false, true])
  func missingOrNewerDiagnosticsCannotInvalidateAnInsertion(newer: Bool) async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let directory = Endpoint.desktop.directory(session: UUID())
    defer { try? FileManager.default.removeItem(at: directory) }
    let id = UUID()
    let verify: LocalChannel.Check = { _ in true }
    let server = try LocalChannel.listen(directory: directory, verify: verify) { channel in
      Task {
        for await line in channel.lines {
          guard let packet = try? JSONDecoder().decode(OlderRequest.self, from: Data(line.utf8))
          else {
            Issue.record("An older desktop could not decode the request")
            return channel.close()
          }
          switch packet {
          case .configure: channel.send(#"{"ready":{"_0":true}}"#)
          case .capture:
            channel.send(
              #"{"target":{"_0":{"id":"\#(id)","pid":77,"name":"Old","bundle":"old.app"}}}"#)
          case .insert(let ticket, _):
            #expect(ticket == id)
            let extra = newer ? #","report":{"method":"futureMethod"}"# : ""
            channel.send(#"{"result":{"_0":true\#(extra)}}"#)
          case .discard: break
          }
        }
      }
    }
    defer { server.stop() }
    let link = try await VoiceLink.connect(
      directory: directory, rightOption: false, verify: verify)
    defer { link.close() }
    log.voice.attach(link, disconnected: {})
    try log.voice.hold(.start)
    try await waitForVoice {
      log.voice.state.dictation.phase == .listening || log.voice.state.failure != nil
    }
    try #require(log.voice.state.dictation.phase == .listening)
    try await log.finish()
    #expect(try log.one()["outcome"] as? String == "delivered")
    #expect(log.voice.state.pending == nil)
  }
}

private enum OlderRequest: Decodable {
  case configure(rightOption: Bool, modes: Bool?)
  case capture, discard
  case insert(UUID, String)
}
