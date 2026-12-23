import Foundation
import HyprAvatarControl
import HyprIPC

@testable import HyprAvatarApp

/// Directs a talk as a film. The voice of the figure needs a tenth of a second for each character.
@MainActor func script(
  _ deck: String, on commands: [[String]] = [], addons: [String: Addon] = [:],
  sizes: [String: Box] = [:], isSilent: Bool = false
) throws -> FilmScript {
  let lights = LightTable()
  var stage = try StageState(light: "day", camera: .auto, lights: lights)
  for args in commands { try stage.apply(args, lights: lights, addons: addons) }
  let voice = try spokenVoice(isSilent: isSilent)
  let talk = try DeckPlan(deck).deck(pages: [], side: .right) { $0 }.film()
  try voice.prepare(talk.words, patience: .seconds(10))
  return FilmTalk(deck: talk, stage: stage, voice: voice, lights: lights, addons: addons)
    .script(sizes)
}

func spokenVoice(isSilent: Bool = false, _ google: FakeGoogle = FakeGoogle()) throws -> VoiceDesk {
  let voice = VoiceDesk(send: { try google.send($0) }, listen: { _, _ in [] })
  voice.use(try GoogleVoice("de-DE-Chirp3-HD-Kore"))
  if !isSilent { voice.unlock("secret") }
  return voice
}
