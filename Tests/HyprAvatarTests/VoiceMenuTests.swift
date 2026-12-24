import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

@MainActor @Test func theMenuOffersEveryVoiceAndMarksTheCurrentOne() throws {
  let fixture = try RuntimeFixture(
    config: #"option("language", "de") option("voice", "de-DE-Chirp3-HD-Kore")"#)
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute([
    "avatar.voice.set", #"{"model":"gemini-3.8-flash-tts","voice":"Puck"}"#,
  ])
  let stage = try #require(fixture.runtime.actions)
  let choices =
    stage.voiceModels + stage.languages + stage.speakers(female: true)
    + stage.speakers(female: false)
  #expect(
    choices.filter(\.isOn).map(\.title) == ["Gemini 3.8 Flash", "Deutsch (Deutschland)", "Puck"])
  #expect(choices.count == VoiceModel.offered.count + VoiceList.languages.count + 30)
  for choice in choices { _ = try AvatarCommand.validated(choice.args) }
}
