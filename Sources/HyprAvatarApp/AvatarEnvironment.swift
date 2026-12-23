import Foundation
import HyprIPC

/// Test sessions keep their files and their socket apart from the personal ones.
package struct AvatarEnvironment: Sendable {
  package let session: UUID?

  package var root: URL { Endpoint.avatar.directory(session: session) }
  package var addons: URL { root.appending(path: "addons") }
  package var scene: URL { root.appending(path: "scene.json") }
  package var photos: URL { root.appending(path: "photos") }
  package var picture: URL { root.appending(path: "picture.png") }
  package var registerGlobalShortcuts: Bool { session == nil }
  package var config: URL {
    guard session == nil else { return root.appending(path: "config.lua") }
    return URL.homeDirectory.appending(path: ".config/hypravatar/config.lua")
  }

  package init(sessionID: String?) throws {
    session = sessionID.flatMap(UUID.init(uuidString:))
    guard sessionID == nil || session != nil else { throw CommandError("Invalid avatar test ID") }
  }
}
