import Foundation

struct Snapshot: Codable {
  var version = 1
  var session: String
  var minimized: Set<String>
  var active: String
  var visible: [String: String]
  var spaces: [String: Workspace]

  init(desktop: Desktop, session: String, minimized: Set<String>) {
    self.session = session
    self.minimized = minimized
    active = desktop.active
    visible = desktop.visible
    spaces = desktop.spaces
  }

  var desktop: Desktop { Desktop(active: active, visible: visible, spaces: spaces) }

  func data() throws -> Data { try JSONEncoder().encode(self) }

  static func read(_ data: Data, session: String) throws -> Snapshot {
    var state = try JSONDecoder().decode(Self.self, from: data)
    guard state.version == 1, Set(state.visible.values).count == state.visible.count,
      state.visible.values.allSatisfy({ state.spaces[$0] != nil })
    else {
      throw CommandError("Unsupported or damaged desktop state")
    }
    if session.isEmpty || state.session != session {
      state.minimized = []
      state.spaces = state.spaces.mapValues {
        Workspace(layout: $0.layout, masterRatio: $0.masterRatio)
      }
      state.session = session
    }
    return state
  }
}
