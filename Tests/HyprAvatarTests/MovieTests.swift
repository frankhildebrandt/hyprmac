import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization
import Testing

@testable import HyprAvatarApp

@MainActor private func stage(_ work: (RuntimeFixture, _ movie: String) throws -> Void) throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let movie = fixture.environment.root.appending(path: "work/clip.mp4")
  try FileManager.default.createDirectory(
    at: movie.deletingLastPathComponent(), withIntermediateDirectories: true)
  try redThenBlue.write(to: movie)
  try work(fixture, movie.path)
}

@MainActor @Test func theDisplayShowsAMovie() throws {
  try stage { fixture, movie in
    try fixture.runtime.execute(["avatar.display.set", #"{"file":"\#(movie)","loop":true}"#])
    let display = try #require(fixture.shown.last?.display)
    #expect(display.source.hasSuffix(".clip") && display.loop == true)
    #expect(abs(try #require(display.movieSeconds) - 2) < 0.05)
    let first = display.source
    try fixture.runtime.execute(["avatar.display.set", #"{"file":"\#(movie)"}"#])
    #expect(fixture.shown.last?.display?.source == first)
    try fixture.runtime.execute(["avatar.display.set", #"{"loop":false}"#])
    #expect(fixture.shown.last?.display?.loop == nil)
  }
}

@MainActor @Test func theClipHoldsEveryFrameInTheOrderOfDecoding() throws {
  try stage { fixture, movie in
    let clip = try MovieClip(URL(filePath: movie))
    #expect(clip.header.codec.hasPrefix("avc1.") && clip.header.samples.count == 20)
    #expect(clip.header.width == 64 && clip.header.height == 36)
    #expect(clip.header.samples.map(\.time).min() == 0 && clip.header.samples[0].isKey)
    #expect(clip.header.samples.map(\.size).reduce(0, +) == clip.data.count)
  }
}

@MainActor @Test func aPlayingDeckShowsTheWholeMovie() throws {
  try stage { fixture, movie in
    let plan = try DeckPlan(
      #"{"autoplay":true,"slides":[{"file":"\#(movie)"},{"card":{"title":"a"}}]}"#)
    let deck = try plan.deck(
      pages: [], side: .right, picture: PictureStore(fixture.environment.root, .slides).take)
    #expect(deck.duration() > 2 && deck.duration() < 3)
  }
}

@MainActor @Test func aMovieAlsoFillsTheBackdropAndReturnsAfterARestart() throws {
  try stage { fixture, movie in
    try fixture.runtime.execute(["avatar.photo.set", #"{"file":"\#(movie)","zoom":1.2}"#])
    let photo = try #require(fixture.shown.last?.photo)
    #expect(photo.source.hasPrefix("/photos/") && photo.source.hasSuffix(".clip"))
    fixture.restart()
    try fixture.runtime.start()
    #expect(fixture.shown.last?.photo == photo)
  }
}

@MainActor @Test func aCardShowsNoMovieAndAMovieMustBeReadable() throws {
  try stage { fixture, movie in
    #expect(throws: CommandError.self) {
      try fixture.runtime.execute([
        "avatar.display.set", #"{"card":{"title":"a","picture":"\#(movie)"}}"#,
      ])
    }
    try Data("no movie".utf8).write(to: URL(filePath: movie))
    let error = #expect(throws: CommandError.self) {
      try fixture.runtime.execute(["avatar.display.set", #"{"file":"\#(movie)"}"#])
    }
    #expect(error?.message.contains("clip.mp4: ") == true)
  }
}

@Test func theMoviesOfACommandAreKnownBeforeItRuns() {
  #expect(AvatarCommand.files(["avatar.display.set", #"{"file":"/a.mov"}"#]) == ["/a.mov"])
  let deck = #"{"slides":[{"file":"/a.mp4"},{"card":{"title":"a","picture":"/b.png"}},{"zoom":2}]}"#
  #expect(AvatarCommand.files(["avatar.deck.open", deck]) == ["/a.mp4", "/b.png"])
  #expect(AvatarCommand.files(["avatar.photo.set", #"{"file":"/a.mov"}"#]) == ["/a.mov"])
  #expect(AvatarCommand.files(["avatar.gesture", "wave"]).isEmpty)
}

@MainActor @Test func aLongMovieIsPreparedInTheBackgroundOnlyOnce() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  let queue = PictureIntake(PictureStore(fixture.environment.root, .slides))
  let reads = Mutex(0)
  let gate = DispatchSemaphore(value: 0)
  @Sendable func ask(_ patience: Duration) throws {
    try queue.prepare(["/long.mov"], patience: patience) { _ in
      reads.withLock { $0 += 1 }
      gate.wait()
      return []
    }
  }
  let error = #expect(throws: CommandError.self) { try ask(.milliseconds(300)) }
  #expect(error?.message.contains("again") == true)
  #expect(throws: CommandError.self) { try ask(.milliseconds(30)) }
  #expect(reads.withLock(\.self) == 1)
  for _ in 0..<2 { gate.signal() }
  try await Task.detached { try ask(.seconds(10)) }.value
}

/// Reading a damaged movie again would only block the app, and nobody would ever learn the reason.
@MainActor @Test func aMovieThatFailsLateNamesItsReasonToTheNextTry() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  let queue = PictureIntake(PictureStore(fixture.environment.root, .slides))
  let reads = Mutex(0)
  @Sendable func ask(_ patience: Duration) throws {
    try queue.prepare(["/damaged.mov"], patience: patience) { _ in
      reads.withLock { $0 += 1 }
      Thread.sleep(forTimeInterval: 0.2)
      throw CommandError("Frame 7 is damaged")
    }
  }
  #expect(throws: CommandError.self) { try ask(.zero) }
  try await Task.sleep(for: .milliseconds(400))
  let error = #expect(throws: CommandError.self) { try ask(.zero) }
  #expect(error?.message == "Frame 7 is damaged" && reads.withLock(\.self) == 1)
  #expect(throws: CommandError.self) { try ask(.seconds(10)) }
  #expect(reads.withLock(\.self) == 2, "a repaired file is read again")
}
