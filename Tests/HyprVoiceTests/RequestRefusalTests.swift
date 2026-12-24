import Foundation
import HyprIPC
import HyprVoice
import Testing

@Test @MainActor func aVisibleDictationIsNamedAsTheReasonForARefusedSettingsRequest() async throws {
  let voice = runtime()
  voice.propose = { _ in Issue.record("The dictation comes first") }
  voice.state.pending = "Private draft"
  let socket = try VoiceSocket(voice)
  defer { socket.close() }
  let reply = try await socket.request("voice.reset")
  let error = try #require(Wire.decode(reply)["error"] as? Message)
  #expect(error["message"] as? String == "Finish or dismiss the current dictation first")
}

@Test @MainActor func anOpenChangeIsNamedAsTheReasonForARefusedSettingsRequest() throws {
  let setup = VoiceSetup(dictionaryFile: temporaryDictionary())
  try setup.offer(["voice.reset"])
  let refusal = #expect(throws: CommandError.self) { try setup.offer(["voice.reset_usage"]) }
  #expect(refusal?.message == "Finish the open change in the HyprVoice settings first")
}
