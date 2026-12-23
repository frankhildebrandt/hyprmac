import Foundation
import HyprDictation
import HyprIPC
import HyprVoice
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct ContextLinkTests {
  let field = ContextField()
  let voice = runtime()

  private func run(_ verify: () -> Void = {}) async throws {
    let directory = Endpoint.desktop.directory(session: UUID())
    defer { try? FileManager.default.removeItem(at: directory) }
    let service = try field.serve(DictationAccess(), in: directory)
    defer { service.stop() }
    let link = try await VoiceLink.connect(
      directory: directory, rightOption: false, verify: { _ in true })
    defer { link.close() }
    voice.link = link
    voice.trusted = { false }
    voice.target = {
      Issue.record("Unexpected direct field access")
      return nil
    }
    field.result = "Elena" as NSString
    try voice.execute(.start, remote: true)
    try await waitForVoice { voice.state.confirmation == .start || voice.state.failure != nil }
    try #require(voice.state.confirmation == .start)
    #expect(field.queries.isEmpty)
    try voice.execute(.start)
    try await waitForVoice {
      voice.state.dictation.phase == .listening || voice.state.failure != nil
    }
    try #require(voice.state.dictation.phase == .listening)
    verify()
    try voice.execute(.stop)
    try await waitForVoice { voice.state.dictation.phase == .idle }
    #expect(voice.state.failure == nil)
    #expect(voice.state.pending == nil)
  }

  @Test func aConfirmedAppleDictationUsesItsPrivateDesktopTicketOnce() async throws {
    voice.settings = try config("option('model', 'apple-dictation')")
    voice.dictation = { hints in
      #expect(hints == ["Elena"])
      return { audio, _, _ in
        for await _ in audio {}
        return "Done"
      }
    }
    try await run()
    #expect(field.queries == [NSRange(location: 0, length: 5)])
  }

  @Test func insertionThroughHyprMacUpdatesTheNextGroqPromptForThatApp() async throws {
    let dictionary = temporaryDictionary()
    let directory = dictionary.deletingLastPathComponent()
    defer { try? FileManager.default.removeItem(at: directory) }
    let setup = VoiceSetup(dictionaryFile: dictionary)
    try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "First", cloud: true))
    try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "Done", cloud: true))
    try setup.loadConfiguration(directory.appending(path: "config.lua"))
    setup.overrides.model = .groqTurbo
    voice.settings = setup.effective
    voice.cloudKey = { _ in "example" }
    for expected in ["First, Done", "Done, First"] {
      voice.cloudSend = { request in
        let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
        #expect(body.contains("name=\"prompt\"\r\n\r\n\(expected)\r\n--"))
        return (Data(#"{"text":"Done"}"#.utf8), 200)
      }
      try await run()
    }
    #expect(field.queries.isEmpty)
  }

  @Test(arguments: [false, true], [VoiceModel.openai, .groqWhisper, .groqTurbo])
  func desktopExcerptsRespectRevocationDuringTheRead(revoke: Bool, model: VoiceModel) async throws {
    let dictionary = temporaryDictionary()
    let directory = dictionary.deletingLastPathComponent()
    defer { try? FileManager.default.removeItem(at: directory) }
    let setup = VoiceSetup(dictionaryFile: dictionary)
    try setup.contexts.set(.cloud, for: field.bundle)
    let lua = directory.appending(path: "config.lua")
    try """
    option('model', '\(model.rawValue)')
    word('*', 'First', {}, {cloud=true})
    word('*', 'Second', {'Elena'}, {cloud=true})
    """.write(to: lua, atomically: true, encoding: .utf8)
    try setup.loadConfiguration(lua)
    voice.settings = setup.effective
    voice.cloudKey = { _ in "example" }
    field.onRead = {
      if revoke {
        do { try setup.contexts.set(.off, for: "example.editor") } catch { Issue.record(error) }
      }
    }
    voice.cloudSend = { request in
      let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
      #expect(body.contains("Elena") == !revoke)
      if model != .openai {
        #expect(body.contains("Second, First\nElena") == !revoke)
      }
      return (Data(#"{"text":"Done"}"#.utf8), 200)
    }
    try await run { #expect(field.queries.isEmpty) }
    #expect(field.queries == [NSRange(location: 0, length: 5)])
  }
}
