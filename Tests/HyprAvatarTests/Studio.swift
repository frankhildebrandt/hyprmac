import Foundation
import HyprAvatarControl
import HyprIPC

@testable import HyprAvatarApp

/// A running app that films into its own folder. The camera waits until the test lets it go on.
@MainActor final class Studio {
  let fixture: RuntimeFixture
  let file: String
  private let folder: URL

  init(
    google: FakeGoogle = FakeGoogle(), config: String? = nil,
    limit: Int = 256 << 20, listen: @escaping VoiceDesk.Listener = { _, _ in [] }
  ) throws {
    fixture = try RuntimeFixture(config: config, google: google, limit: limit, listen: listen)
    try fixture.runtime.start()
    folder = fixture.environment.root.appending(path: "films")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    file = folder.appending(path: "talk.mp4").path
  }

  var files: [String] {
    get throws { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }
  }

  var status: Message? {
    get throws { try fixture.runtime.execute(["avatar.status"])["film"] as? Message }
  }

  func has(_ state: String) -> Bool { (try? status?["state"] as? String) == state }

  @discardableResult func export(_ fields: Message = [:]) throws -> Message {
    let film: Message = ["file": file, "deck": ["slides": [["card": ["title": "a"]]]]]
    return try fixture.runtime.execute([
      "avatar.film.export", Wire.encode(film.merging(fields) { $1 }),
    ])
  }

  func content() throws -> String { try String(contentsOfFile: file, encoding: .utf8) }

  /// With a voice and its key. The app keeps recordings up to this limit.
  static func speaking(
    _ google: FakeGoogle, limit: Int = 256 << 20,
    listen: @escaping VoiceDesk.Listener = { _, _ in [] }
  ) throws -> Studio {
    let studio = try Studio(
      google: google, config: #"option("voice", "de-DE-Chirp3-HD-Kore")"#, limit: limit,
      listen: listen)
    studio.fixture.runtime.useVoiceKey("secret", for: .cloud)
    return studio
  }

  func cancel() throws { try fixture.runtime.execute(["avatar.film.cancel"]) }
}

/// A talk with one slide for each text.
func sentences(_ texts: String...) -> Message {
  ["deck": ["slides": texts.map { ["card": ["title": "a"], "say": $0] as Message }]]
}
