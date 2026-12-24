import Foundation
import HyprIPC
import HyprVoice
import Testing

@Test @MainActor func aVisibleDictationIsNamedAsTheReasonForARefusedSettingsRequest() async throws {
  let session = UUID()
  defer { try? FileManager.default.removeItem(at: Endpoint.voice.directory(session: session)) }
  let voice = runtime()
  voice.propose = { _ in Issue.record("The dictation comes first") }
  voice.state.pending = "Private draft"
  let server = try voice.listen(session: session)
  defer { server.stop() }
  let line = #"{"jsonrpc":"2.0","id":1,"method":"voice.reset","params":{}}"#
  let reply = try await Endpoint.voice.exchange(line, session: session)
  let error = try #require(Wire.decode(reply)["error"] as? Message)
  #expect(error["message"] as? String == "Finish or dismiss the current dictation first")
}

@Test @MainActor func anOpenChangeIsNamedAsTheReasonForARefusedSettingsRequest() throws {
  let setup = VoiceSetup(dictionaryFile: temporaryDictionary())
  try setup.offer(["voice.reset"])
  let refusal = #expect(throws: CommandError.self) { try setup.offer(["voice.reset_usage"]) }
  #expect(refusal?.message == "Finish the open change in the HyprVoice settings first")
}
