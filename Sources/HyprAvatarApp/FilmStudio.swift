import Foundation
import HyprAvatarControl

/// Makes films and pages on a stage of its own that has no window. The visible one goes on meanwhile.
@MainActor struct FilmStudio {
  let files: URL
  let addons: URL
  let pictures: URL

  /// Bits for each point of a picture. Edges of text and confetti stay clean with it.
  private static let quality = 0.16

  /// Without a format the talk becomes a PDF.
  func make(
    _ talk: FilmTalk, _ format: FilmFormat?, _ file: URL, _ progress: (Double) -> Void
  ) async throws {
    guard let format else { return try await print(talk, file, progress) }
    try await shoot(talk, format, file, progress)
  }

  func shoot(
    _ talk: FilmTalk, _ format: FilmFormat, _ file: URL, _ progress: (Double) -> Void
  ) async throws {
    let stage = StageView(files: files, addons: addons, pictures: pictures)
    try await stage.prepareForFilm()
    let script = talk.script(try await stage.measure(talk.script().sources))
    for design in Set(talk.pages.compactMap(\.design)) { try await stage.check(design) }
    let points = Double(format.width * format.height * format.fps)
    try await stage.open(script.opening, format, bitrate: Int(points * Self.quality))
    let count = max(1, Int((script.seconds * Double(format.fps)).rounded()))
    var film: FilmFile?
    /// The first portion brings what the file needs to begin.
    func add(_ portion: FilmPortion) async throws {
      if film == nil, !portion.pictures.isEmpty {
        film = try FilmFile(file, format, setup: portion.setup, soundRate: script.sound.rate)
        await film?.begin(script.sound, pictures: count)
      }
      try await film?.add(portion.pictures)
    }
    do {
      var cues = script.cues[...]
      for start in stride(from: 0, to: count, by: format.fps) {
        let end = min(start + format.fps, count)
        let due = cues.prefix { $0.seconds <= Double(end - 1) / Double(format.fps) + 1e-6 }
        cues = cues.dropFirst(due.count)
        try await add(stage.shoot(start..<end, Array(due)))
        progress(Double(end) / Double(count))
      }
      try await add(stage.finishFilm())
      try await film?.finish()
    } catch {
      await film?.cancel()
      throw error
    }
  }
}
