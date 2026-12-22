import Foundation
import HyprVoice
import Testing

private final class FakeCLI {
  let directory = FileManager.default.temporaryDirectory.appending(path: "voice test \(UUID())")
  var tool: URL { directory.appending(path: "Speech Tool") }

  init(_ script: String) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    try ("#!/bin/sh\nset -eu\n" + script + "\n").write(to: tool, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: tool.path)
  }

  deinit { try? FileManager.default.removeItem(at: directory) }

  func settings(_ provider: String, _ extra: String = "") throws -> VoiceSettings {
    try config(
      """
      option("locale", "de-DE")
      option("model", "\(provider)")
      option("\(provider)_binary", "\(tool.path)")
      \(extra)
      """)
  }
}

@Test func externalRecognizerReceivesOnlyPrivateWaveOutputPathAndLocaleThenCleansUp() async throws {
  let fixture = try FakeCLI(
    #"""
    [ "$#" = 3 ]
    [ "$3" = "de-DE" ]
    [ "$(head -c 4 "$1")" = RIFF ]
    [ "$(stat -f %Lp "$(dirname "$1")")" = 700 ]
    [ "$HF_HUB_OFFLINE" = 1 ]
    [ -z "${OPENAI_API_KEY-}" ]
    printf "Überprüfung\n%s" "$1" > "$2"
    """#)
  let settings = try fixture.settings("external")
  let output = try await settings.local.transcribe(
    Recording().wave, for: settings.profile(for: "any"))
  let lines = output.components(separatedBy: "\n")
  try #require(lines.count == 2)
  #expect(lines.first == "Überprüfung")
  #expect(!FileManager.default.fileExists(atPath: lines[1]))
}

@Test(.timeLimit(.minutes(1))) @MainActor
func anEmptyLocalResultFileDismissesTheOverlayWithoutAnError() async throws {
  let fixture = try FakeCLI(#": > "$2""#)
  let voice = runtime()
  voice.settings = try fixture.settings("external")
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
  #expect(!voice.state.visible)
}

@Test func aTimedOutRecognizerIsReapedAndCannotKeepItsRecording() async throws {
  let fixture = try FakeCLI(
    #"""
    printf "%s\n%s" "$$" "$1" > "${0%/*}/started"
    exec /bin/sleep 3
    """#)
  let settings = try fixture.settings("external")
  await #expect(throws: VoiceFailure.timeout) {
    try await settings.local.transcribe(
      Recording().wave, for: settings.profile(for: "any"),
      timeout: .seconds(1))
  }
  let info = try String(contentsOf: fixture.directory.appending(path: "started"), encoding: .utf8)
    .components(separatedBy: "\n")
  let pid = try #require(Int32(info[0]))
  #expect(kill(pid, 0) == -1)
  #expect(!FileManager.default.fileExists(atPath: info[1]))
}

@Test func whisperReceivesTheAppLanguageAndItsGGMLFileAsSingleArguments() async throws {
  let fixture = try FakeCLI(
    #"""
    [ "$1" = --model ] && [ -f "$2" ] || exit 1
    [ "$3" = --language ] && [ "$4" = de ] || exit 1
    [ "$5" = --output-txt ] && [ "$6" = --output-file ] || exit 1
    [ "$8" = --file ] && [ "$(head -c 4 "$9")" = RIFF ] || exit 1
    printf "Schönen Tag." > "$7.txt"
    """#)
  let model = fixture.directory.appending(path: "German model.bin")
  let settings = try fixture.settings("whisper", "option('whisper_model','\(model.path)')")
  let profile = settings.profile(for: "any")
  await #expect(throws: VoiceFailure.missingModel) {
    try await settings.local.transcribe(Recording().wave, for: profile)
  }
  try Data([0]).write(to: model)
  let words = try await settings.local.transcribe(Recording().wave, for: profile)
  #expect(words == "Schönen Tag.")
}

@Test func parakeetNeedsBothLocalFilesAndWritesPlainTextOffline() async throws {
  let fixture = try FakeCLI(
    #"""
    [ "$1" = --model ] && [ -f "$2/model.safetensors" ] || exit 1
    [ "$3" = --output-dir ] && [ -d "$4" ] || exit 1
    [ "$5" = --output-format ] && [ "$6" = txt ] || exit 1
    [ "$7" = --output-template ] && [ "$8" = result ] || exit 1
    [ "$HF_HUB_OFFLINE" = 1 ] && [ "$(head -c 4 "$9")" = RIFF ] || exit 1
    printf "Auf dem Mac." > "$4/$8.txt"
    """#)
  let settings = try fixture.settings(
    "parakeet", "option('parakeet_model','\(fixture.directory.path)')")
  let profile = settings.profile(for: "any")
  for name in ["config.json", "model.safetensors"] {
    await #expect(throws: VoiceFailure.missingModel) {
      try await settings.local.transcribe(Recording().wave, for: profile)
    }
    try Data([0]).write(to: fixture.directory.appending(path: name))
  }
  let output = try await settings.local.transcribe(Recording().wave, for: profile)
  #expect(output == "Auf dem Mac.")
}
