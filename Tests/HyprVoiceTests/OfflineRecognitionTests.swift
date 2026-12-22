import Foundation
import HyprVoice
import Testing

@Test @MainActor func selectedDownloadsRunTheBundledEngineInsteadOfCustomLuaPaths() async throws {
  let fs = FileManager.default
  let root = fs.temporaryDirectory.appending(component: UUID().uuidString)
  let storage = SpeechStorage(root: root)
  let engine = root.appending(component: "engine")
  defer { try? fs.removeItem(at: root) }
  let setup = VoiceSetup()
  setup.settings = try config(
    """
    option("whisper_model","/unused.bin")
    option("parakeet_model","/unused")
    option("locale","de-DE")
    """)
  let digest = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
  for choice in [VoiceChoice.whisperTiny, .whisperBase, .whisperSmall, .parakeet] {
    let source = try #require(choice.pack)
    let pack = SpeechPack(
      "example/model", source.revision,
      source.files.map {
        (
          $0.name, 3,
          $0.name.hasSuffix(".txt") ? "f2ba8f84ab5c1bce84a7b441cb1959cfc7093b7f" : digest
        )
      })
    setup.library = ModelLibrary(
      storage: storage, engine: engine, pack: { $0 == choice ? pack : nil })
    setup.overrides.model = choice
    let effective = setup.effective
    let profile = effective.profile(for: "chat")
    let models = effective.local
    await #expect(throws: VoiceFailure.missingModel) {
      try await models.transcribe(Data([97, 98, 99]), for: profile)
    }
    try await storage.install(pack, fetch: { _, url, _ in try Data("abc".utf8).write(to: url) })
    let script = """
      #!/bin/sh
      set -eu
      test "$2" = de
      test "$(cat "$3")" = abc
      for input in "$5" "$6" "$7" "${8:-$7}"; do test "$(cat "$input")" = abc; done
      printf "%s|" "$1" > "$4"
      shift 4
      for file; do printf "%s|" "${file##*/}"; done >> result.txt
      """
    try script.write(to: engine, atomically: true, encoding: .utf8)
    try fs.setAttributes([.posixPermissions: 0o700], ofItemAtPath: engine.path)
    let text = try await models.transcribe(Data("abc".utf8), for: profile)
    #expect(text == profile.model.rawValue + "|" + pack.files.map { $0.name + "|" }.joined())
    try Data("xyz".utf8).write(to: storage.folder(pack).appending(component: pack.files[0].name))
    await #expect(throws: VoiceFailure.missingModel) {
      try await models.transcribe(Data("abc".utf8), for: profile)
    }
  }
}

@Test func longOfflineDictationsSplitAtQuietIntervalsWithoutDroppingSamples() {
  let rate = 16_000
  var input = [Float](repeating: 0.5, count: 73 * rate)
  let quiet = (22 * rate)..<(22 * rate + rate / 4)
  input.replaceSubrange(quiet, with: repeatElement(Float.zero, count: quiet.count))
  input.withUnsafeBufferPointer { audio in
    let parts = OfflineAudio.sections(audio)
    #expect(parts.count == 3)
    #expect(quiet.contains(parts[0].upperBound))
    #expect(parts.allSatisfy { $0.count <= 28 * rate })
    #expect(zip(parts, parts.dropFirst()).allSatisfy { $0.upperBound == $1.lowerBound })
    #expect(parts.first?.lowerBound == 0)
    #expect(parts.last?.upperBound == audio.count)
  }
  [Float](repeating: 0, count: 1100).withUnsafeBufferPointer {
    #expect(OfflineAudio.sections($0) == [0..<1100])
  }
}
