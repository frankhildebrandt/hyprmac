import Foundation
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func downloadsAreOptInCancellableAndSeparateFromTemporaryModelSelection() async throws {
  let fs = FileManager.default
  let root = fs.temporaryDirectory.appending(component: UUID().uuidString)
  defer { try? fs.removeItem(at: root) }
  let pack = SpeechPack(
    "example/model", "v1",
    [
      ("model.onnx", 3, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    ])
  let library = ModelLibrary(
    storage: SpeechStorage(root: root),
    engine: URL(fileURLWithPath: "/usr/bin/true"), pack: { $0 == .parakeet ? pack : nil })
  let setup = VoiceSetup()
  setup.library = library
  setup.fetch = { _, _, progress in
    progress(2)
    try await Task.sleep(for: .seconds(50))
  }
  setup.overrides.model = .parakeet
  #expect(setup.downloading == nil)
  #expect(setup.available.isEmpty)
  setup.download(.parakeet)
  try await waitForVoice { setup.received == 2 }
  #expect(setup.downloading == .parakeet)
  try setup.offer(["voice.cancel_download"])
  #expect(setup.proposal != nil)
  #expect(setup.downloading == .parakeet)
  setup.acceptChange()
  try await waitForVoice { setup.downloading == nil }
  #expect(setup.available.isEmpty)
  #expect(setup.downloadError == nil)
  setup.resetOverrides()
  setup.fetch = { _, url, _ in try Data("bad".utf8).write(to: url) }
  setup.download(.parakeet)
  try await waitForVoice { setup.downloading == nil }
  #expect(setup.downloadError == .parakeet)
  setup.fetch = { _, url, _ in try Data("abc".utf8).write(to: url) }
  setup.download(.parakeet)
  try await waitForVoice { setup.downloading == nil }
  #expect(setup.available == [.parakeet])
  #expect(setup.downloadError == nil)
  #expect(setup.effective.profile(for: "mail").model == .apple)
  let restarted = VoiceSetup()
  restarted.library = library
  await restarted.refreshModels()
  #expect(restarted.available == [.parakeet])
  #expect(!restarted.overrides.active)
}

@Test @MainActor func usingAnAppleModelAlsoSelectsItsPreparedLanguage() throws {
  let setup = VoiceSetup()
  setup.settings = try config("option('locale','en-US') app('mail',{locale='de-DE'})")
  setup.useApple("de-DE", engine: .standard)
  #expect(setup.effective.profile(for: "chat").locale == "de-DE")
  #expect(setup.effective.profile(for: "mail").model == .apple)
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "chat").locale == "en-US")
  #expect(setup.effective.profile(for: "mail").locale == "de-DE")
}
