import Foundation
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

/// The setup of an H.264 film, as a compressor sends it with its first picture.
private let setup = Data([
  1, 0x42, 0xc0, 0x1e, 0xff, 0xe1, 0, 10, 0x67, 0x42, 0xc0, 0x1e, 0xda, 2, 0x80, 0xbf, 0xe5, 0x40,
  1, 0, 4, 0x68, 0xce, 0x3c, 0x80,
])

/// AVFoundation ends the whole app if the file goes away while a sound still waits for its place in it. The moments
/// lie so close together that some of them meet every state of a waiting sound.
@Test(.timeLimit(.minutes(1))) func aFilmCanBeCancelledAtAnyMomentOfItsSound() async throws {
  for moment in 0..<200 {
    let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".mp4")
    let film = try FilmFile(url, FilmFormat(), setup: setup, soundRate: Soundtrack.usualRate)
    await film.begin(Soundtrack(), pictures: 100_000)
    try await Task.sleep(for: .microseconds(50 * moment))
    await film.cancel()
    #expect(!FileManager.default.fileExists(atPath: url.path))
  }
}
