import Foundation
import HyprIPC

/// Test sessions keep their files and their socket apart from the personal ones.
struct AvatarEnvironment: Sendable {
  let session: UUID?

  var root: URL { Endpoint.avatar.directory(session: session) }
  var addons: URL { root.appending(path: "addons") }
  var scene: URL { root.appending(path: "scene.json") }
  var ownVoices: URL { root.appending(path: "own-voices.json") }
  var elevenVoices: URL { root.appending(path: "elevenlabs-voices.json") }
  var picture: URL { root.appending(path: "picture.png") }
  var registerGlobalShortcuts: Bool { session == nil }
  var config: URL {
    guard session == nil else { return root.appending(path: "config.lua") }
    return URL.homeDirectory.appending(path: ".config/hypravatar/config.lua")
  }

  init(sessionID: String?) throws {
    session = sessionID.flatMap(UUID.init(uuidString:))
    guard sessionID == nil || session != nil else { throw CommandError("Invalid avatar test ID") }
  }
}
