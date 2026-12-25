import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let captain = "21m00Tcm4TlvDq8ikWAM"
private let robot = "JBFqnCBsd6RMkjVDRZzb"

private func eleven(_ patch: String = #"{"voice":"\#(captain)"}"#) throws -> Voice {
  try VoicePatch(patch).applied(to: Voice("de-DE-Chirp3-HD-Kore"))
}

@Test func aVoiceOfElevenLabsBringsItsModelAndAnotherSpeakerLeavesIt() throws {
  let voice = try eleven()
  #expect(voice.model.rawValue == "eleven_v4" && voice.speaker == captain)
  #expect(voice.language == "de-DE" && voice.model.followsDirections)
  let flash = try eleven(#"{"model":"eleven_flash_v2_5","voice":"\#(captain)"}"#)
  #expect(!flash.model.followsDirections)
  let other = try VoicePatch(#"{"voice":"\#(robot)"}"#).applied(to: flash)
  #expect(other.model == flash.model && other.speaker == robot)
  #expect(try VoicePatch(#"{"style":"calm"}"#).applied(to: flash).speaker == captain)
  let puck = try VoicePatch(#"{"voice":"Puck"}"#).applied(to: voice)
  #expect(puck.model == .chirp && puck.speaker == "Puck")
  let gemini = try VoicePatch(#"{"model":"gemini-3.8-flash-tts"}"#).applied(to: voice)
  #expect(gemini.model == .flash && gemini.speaker == "Kore")
  #expect(try VoicePatch(#"{"voice":"voice_x"}"#).applied(to: voice).model == .sound)
}

@Test(arguments: [
  #"{"model":"eleven_v4"}"#, #"{"model":"eleven_v4","voice":"Puck"}"#,
  #"{"model":"eleven_v4","voice":"voice_x"}"#, #"{"model":"eleven_v1","voice":"\#(captain)"}"#,
  #"{"model":"Chirp3-HD","voice":"\#(captain)"}"#,
  #"{"model":"openai-sound","voice":"\#(captain)"}"#, #"{"voice":"21m00Tcm4TlvDq8ikWA/"}"#,
])
func aModelOfElevenLabsNeedsOneOfItsVoices(_ patch: String) {
  #expect(throws: CommandError.self) { try VoicePatch(patch) }
}

@Test func elevenV4GetsTheDirectionsAndTheWords() throws {
  let voice = try eleven(#"{"voice":"\#(captain)","style":"calm"}"#)
  let lines = Line.all(in: "[flüsternd] Siehe [1] <sigh> gut. [] Weiter.")
  let request = try voice.request(for: lines[0], key: "secret")
  #expect(
    request.url?.absoluteString
      == "https://api.elevenlabs.io/v1/text-to-speech/\(captain)?output_format=pcm_24000")
  #expect(request.httpMethod == "POST")
  #expect(request.value(forHTTPHeaderField: "xi-api-key") == "secret")
  #expect(request.value(forHTTPHeaderField: "X-Goog-Api-Key") == nil)
  #expect(
    try body(request) == [
      "text": "[flüsternd] Siehe (1) [sigh] gut.", "model_id": "eleven_v4", "language_code": "de",
    ])
  #expect(try body(voice.request(for: lines[1], key: "secret"))?["text"] == "[calm] Weiter.")
}

/// This model would read a direction aloud, and it stumbles over digits.
@Test func elevenFlashGetsOnlyTheWordsWithItsNumbersSpelledOut() throws {
  let voice = try eleven(
    #"{"model":"eleven_flash_v2_5","voice":"\#(captain)","style":"calm"}"#)
  let request = try voice.request(
    for: Line.all(in: "[laut] Es sind 12 <sigh> Euro.")[0], key: "secret")
  #expect(try body(request)?["text"] == "Es sind zwölf Euro.")
}

@Test(arguments: [("cmn-CN", "zh"), ("nb-NO", "no"), ("yue-HK", "yue"), ("en-GB", "en")])
func elevenLabsKnowsTheLanguagesByShorterNames(_ language: String, _ code: String) throws {
  let voice = try eleven(#"{"voice":"\#(captain)","language":"\#(language)"}"#)
  #expect(try body(voice.request(for: "Hallo.", key: "secret"))?["language_code"] == code)
}

@Test func theAnswerOfElevenLabsIsTheSoundItself() throws {
  let recording = try VoiceService.elevenLabs.recording(from: Data(count: 48_000), status: 200)
  #expect(recording == Recording(samples: Data(count: 48_000), rate: 24_000))
  #expect(throws: CommandError.self) {
    try VoiceService.elevenLabs.recording(from: Data(), status: 200)
  }
}

@Test(arguments: [
  (#"{"detail":{"code":"invalid_api_key","message":"Invalid API key"}}"#, "Invalid API key"),
  (#"{"detail":[{"loc":["body"],"msg":"field required"}]}"#, "field required"),
  (#"{"detail":"Not found"}"#, "Not found"), ("oops", "Error 400"),
])
func aRefusalOfElevenLabsIsNamed(_ answer: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) {
    try VoiceService.elevenLabs.recording(from: Data(answer.utf8), status: 400)
  }
  #expect(error?.message == "ElevenLabs: " + reason)
}

private func body(_ request: URLRequest) throws -> [String: String]? {
  try JSONSerialization.jsonObject(with: #require(request.httpBody)) as? [String: String]
}
