import Foundation
import HyprAvatarControl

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
  try voice.prepare(talk.words(), patience: .seconds(10))
  return FilmTalk(
    deck: talk, stage: stage, voice: voice, lights: lights, addons: addons, recording: { _ in nil }
  )
  .script(sizes)
}

/// Directs an empty stage whose time only passes when the test moves its clock.
@MainActor func director(_ clock: FilmClock) throws -> Director {
  let lights = LightTable()
  return Director(
    try StageState(light: "day", camera: .auto, lights: lights), clock: clock,
    voice: try spokenVoice(), equipment: { (lights, [:], { _ in nil }) }, present: { _ in },
    play: { _ in })
}

/// A talk whose voice is still missing.
@MainActor func talk(_ deck: String, _ google: FakeGoogle) throws -> FilmTalk {
  let lights = LightTable()
  return FilmTalk(
    deck: try DeckPlan(deck).deck(pages: [], side: .right) { $0 }.film(),
    stage: try StageState(light: "day", camera: .auto, lights: lights),
    voice: try spokenVoice(google), lights: lights, addons: [:], recording: { _ in nil })
}

func spokenVoice(isSilent: Bool = false, _ google: FakeGoogle = FakeGoogle()) throws -> VoiceDesk {
  let voice = VoiceDesk(
    send: { try google.send($0) }, sound: FakeSound().call, listen: { _, _ in [] })
  voice.use(try Voice("de-DE-Chirp3-HD-Kore"))
  if !isSilent { voice.unlock([.cloud: "secret"]) }
  return voice
}
