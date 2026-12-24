import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// A sound that is silent for one second and loud for the next three.
private let quietThenLoud: Data = {
  let loud: [Int16] = (0..<12000).flatMap { _ in [9000, -9000] }
  let samples = Data(count: 16000) + loud.withUnsafeBytes { Data($0) }
  return Recording(samples: samples, rate: 8000).wav
}()

@MainActor private func stage(_ work: (RuntimeFixture, _ song: String) throws -> Void) throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let song = fixture.environment.root.appending(path: "work/song.wav")
  try FileManager.default.createDirectory(
    at: song.deletingLastPathComponent(), withIntermediateDirectories: true)
  try quietThenLoud.write(to: song)
  try work(fixture, song.path)
}

private func command(_ song: String, _ rest: String = "") -> [String] {
  [
    "avatar.display.set",
    #"{"card":{"song":{"file":"\#(song)","sections":[{"text":"Intro","from":0},{"text":"Drop","from":1}]\#(rest)}}}"#,
  ]
}

@Test func theLoudnessOfASongIsReadFromItsFile() throws {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".wav")
  defer { try? FileManager.default.removeItem(at: file) }
  try quietThenLoud.write(to: file)
  let wave = try SoundWave(file)
  #expect(wave.seconds == 4)
  #expect(wave.levels.count == SoundWave.count)
  #expect(wave.levels[10] == 0 && wave.levels[SoundWave.count / 2] == 1 && wave.levels.last == 1)
}

@MainActor @Test func theDisplayShowsTheCourseOfASong() throws {
  try stage { fixture, song in
    try fixture.runtime.execute(command(song))
    let first = try #require(fixture.shown.last?.display)
    #expect(first.card?.entries == 2 && first.card?.song?.file.hasSuffix(".wave") == true)
    try fixture.runtime.execute(command(song, #","at":2.5"#))
    let next = try #require(fixture.shown.last?.display)
    #expect(next.source == first.source && next.card?.song?.at == 2.5)
    fixture.restart()
    try fixture.runtime.start()
    #expect(fixture.shown.last?.display?.source == first.source)
  }
}

@MainActor @Test func onlyASongIsShownAsASong() throws {
  try stage { fixture, song in
    let picture = fixture.environment.root.appending(path: "work/song.txt").path
    try "text".write(toFile: picture, atomically: true, encoding: .utf8)
    for faulty in [
      command(picture), command(song, #","at":4.5"#),
      ["avatar.photo.set", #"{"file":"\#(song)"}"#],
      ["avatar.display.set", #"{"file":"\#(song)"}"#],
      ["avatar.display.set", #"{"card":{"title":"a","picture":"\#(song)"}}"#],
    ] {
      #expect(throws: CommandError.self, "\(faulty)") { try fixture.runtime.execute(faulty) }
    }
  }
}

@Test(arguments: [
  (#"{"song":{"sections":[{"text":"a","from":0}]}}"#, "file of song"),
  (#"{"song":{"file":"/a.mp3","sections":[]}}"#, "sections as a list of 1 to 16"),
  (
    #"{"song":{"file":"/a.mp3","sections":[{"text":"a","from":9},{"text":"b","from":9}]}}"#,
    "sections in their order"
  ),
  (#"{"song":{"file":"/a.mp3","sections":[{"text":"a","from":0}]},"qr":"x"}"#, "no room"),
])
func aFaultySongNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try DisplayPatch(#"{"card":\#(json)}"#) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}
