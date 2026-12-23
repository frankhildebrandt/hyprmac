import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@Test func aSpeechIsSplitIntoPhrasesThatFollowEachOther() {
  let long =
    "Heute zeige ich euch, was die neue Bühne alles kann, und warum es beim Erklären so viel Spaß macht, wenn die Bilder mitlaufen."
  let speech = Speech("Hallo zusammen!  \(long)\nBis bald.", after: nil)
  #expect(speech.phrases.first?.text == "Hallo zusammen!")
  #expect(speech.phrases.last?.text == "Bis bald.")
  #expect(speech.phrases.count == 4 && speech.phrases.allSatisfy { $0.text.count <= 88 })
  #expect(speech.phrases[1].text.hasSuffix(","))
  #expect(speech.phrases[1...2].map(\.text).joined(separator: " ") == long)
  for (phrase, next) in zip(speech.phrases, speech.phrases.dropFirst()) {
    #expect(phrase.start < phrase.end && phrase.end < next.start)
  }
}

@MainActor @Test func theReplyTellsHowLongTheFigureTalks() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let reply = try fixture.runtime.execute(["avatar.say", "Ja."])
  let seconds = try #require(reply["seconds"] as? Double)
  #expect(seconds > 0.5 && seconds < 2)
  let first = try #require(fixture.shown.last?.speech)
  try fixture.runtime.execute(["avatar.say", "Nein."])
  #expect(fixture.shown.last?.speech?.serial == first.serial + 1)
  try await Task.sleep(for: .seconds(1.5))
  #expect(fixture.shown.last?.speech == nil)
}

@MainActor @Test func silenceEndsTheSpeechAndARestartDoesNotRepeatIt() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.say", "Einen Moment bitte."])
  try fixture.runtime.execute(["avatar.silence"])
  #expect(fixture.shown.last?.speech == nil)
  try fixture.runtime.execute(["avatar.say", "Einen Moment bitte."])
  fixture.restart()
  try fixture.runtime.start()
  #expect(fixture.shown.last?.speech == nil)
}

@Test(arguments: ["", "  \n", String(repeating: "a", count: 4001)])
func aSpeechNeedsWords(_ text: String) {
  #expect(throws: CommandError.self) { try AvatarCommand.validated(["avatar.say", text]) }
}
