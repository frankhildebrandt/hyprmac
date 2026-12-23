import Foundation
import HyprAvatarControl
import Speech
import Testing

@testable import HyprAvatarApp

/// Let macOS speak into a file. Nothing is audible.
private func spoken(_ text: String) throws -> Recording {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".wav")
  defer { try? FileManager.default.removeItem(at: file) }
  let say = Process()
  say.executableURL = URL(filePath: "/usr/bin/say")
  say.arguments = ["-v", "Anna", "-o", file.path, "--data-format=LEI16@24000", text]
  try say.run()
  say.waitUntilExit()
  return try Recording(wav: Data(contentsOf: file))
}

/// Needs the German speech model of macOS, which not every Mac has.
@Test(.enabled { await SpeechTranscriber.installedLocales.contains(Locale(identifier: "de_DE")) })
func macOSHearsTheWordsOfARecording() throws {
  let text = "Du hast mir heute früh drei Hinweise gegeben. Schau mal, was gleich passiert."
  let recording = try spoken(text)
  let heard = try WordListener.hear(recording, language: "de-DE")
  let words = try #require(WordTimes.of(text, heard: heard, pauses: recording.pauses))
  #expect(words.count == 13)
  #expect(words[8].start - words[7].end > 0.15)
  #expect(zip(words, words.dropFirst()).allSatisfy { $0.end <= $1.start + 1e-9 })
}

@Test func withoutAModelOrASoundNothingIsHeard() throws {
  #expect(try WordListener.hear(.silence(0), language: "de-DE").isEmpty)
  #expect(try WordListener.hear(.silence(0.5), language: "xx-XX").isEmpty)
}
