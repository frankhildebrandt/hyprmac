import Foundation
import HyprAvatarControl
import HyprIPC

/// The add-on that shows a recording as a figure. The code for it is part of the stage, so that old recordings also
/// get its improvements.
struct TakeFolder {
  static let clip = "take.clip"
  private static let main = "main.mjs"

  let root: URL
  let id: String
  let name: String
  let language: String

  /// Cut the person out and write all files. This takes a while.
  func fill(
    from movie: URL, _ tools: TakeTools, progress: @MainActor (Double) -> Void
  ) async throws {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let draft = root.appending(path: "draft.mp4")
    let outline = try await withTaskExecutorPreference(BlockingExecutor()) {
      async let sound: Void = TakeSound.fill(
        root, from: movie, language: language, hear: tools.hear)
      let outline = try await TakeCutter(mask: tools.mask).cut(
        movie, to: draft, progress: progress)
      try await sound
      return outline
    }
    let clip = try await MovieClip.read(draft)
    try FileManager.default.removeItem(at: draft)
    try clip.encoded.write(to: root.appending(path: Self.clip))
    try write(manifest(seconds: clip.header.seconds), to: "addon.json")
    try write(module(outline), to: Self.main)
  }

  private func write(_ text: String, to file: String) throws {
    try text.write(to: root.appending(path: file), atomically: true, encoding: .utf8)
  }

  private func module(_ outline: TakeOutline) throws -> String {
    let place = String(decoding: try JSONEncoder().encode(outline), as: UTF8.self)
    return "export default kit => kit.presenter('\(Self.clip)', \(place))\n"
  }

  /// The movements of a recording are fixed, so no shared gesture or mood suits it.
  private func manifest(seconds: Double) throws -> String {
    try Wire.encode([
      "format": 1, "id": id, "name": name, "kind": "avatar", "main": Self.main,
      "prompt":
        "The recording of a real person that lasts \(Int(seconds.rounded())) seconds. It waits at its first picture until play starts it with its sound. avatar.take.transcript tells its words.",
      "gestures": [String](), "moods": [String](),
      "functions": [
        "play": ["description": "Play the recording from the beginning"],
        "seek": [
          "description": "Play the recording from this second on",
          "parameters": ["at": ["type": "number", "default": 0, "minimum": 0, "maximum": seconds]],
        ],
        "pause": ["description": "Stop the recording at its current picture"],
        "subtitles": [
          "description": "Show or hide the spoken words from the next start on",
          "parameters": ["shown": ["type": "boolean", "default": true]],
        ],
        "look": [
          "description": "Show the person in natural colours or as a projection of the holodeck",
          "parameters": [
            "style": ["type": "string", "enum": ["natural", "hologram"], "default": "natural"]
          ],
        ],
      ],
    ])
  }
}
