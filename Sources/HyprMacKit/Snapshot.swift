import Foundation

struct Snapshot: Codable {
  var version = 1
  private var tiling: Bool?
  var resumeTiling: Bool { tiling ?? false }
  var session: String
  var minimized: Set<String>
  var active: String
  var visible: [String: String]
  var spaces: [String: Workspace]
  private var relocationSources: [String: NativeDesktop]?

  init(desktop: Desktop, session: String, minimized: Set<String>, tiling: Bool? = nil) {
    self.tiling = tiling
    self.session = session
    self.minimized = minimized
    active = desktop.active
    visible = desktop.visible
    spaces = desktop.spaces
    for (name, space) in spaces where space.appBundles != nil {
      let apps = Set(space.appRule?.rows.flatMap(\.apps) ?? [])
      spaces[name]?.bundles = space.bundles.filter { apps.contains($0.value.bundle) }
    }
    relocationSources = desktop.relocationSources.isEmpty ? nil : desktop.relocationSources
  }

  var desktop: Desktop {
    Desktop(
      active: active, visible: visible, spaces: spaces, relocationSources: relocationSources ?? [:])
  }

  func data() throws -> Data { try JSONEncoder().encode(self) }

  static func read(_ data: Data, session: String) throws -> Snapshot {
    var state = try JSONDecoder().decode(Self.self, from: data)
    var seen = Set<String>()
    var selected = Set<NativeDesktop>()
    for space in state.spaces.values {
      if let location = space.location, location.selected,
        !selected.insert(location.screen).inserted
      {
        throw CommandError("Multiple selected workspaces on the same macOS desktop")
      }
      let ids = space.order + space.floating.keys
      guard (0.1...0.9).contains(space.masterRatio), space.tree?.valid ?? true,
        space.bundles.keys.allSatisfy(ids.contains),
        space.stackWeights?.allSatisfy({ id, weight in
          space.order.contains(id) && weight >= CGFloat.ulpOfOne && weight <= 1
        }) ?? true,
        (space.tree?.ids.sorted() ?? []) == space.order.sorted(),
        space.focus.map({ ids.contains($0) }) ?? true,
        ids.allSatisfy({ !$0.isEmpty && seen.insert($0).inserted })
      else { throw CommandError("Inconsistent layout state") }
    }
    guard state.minimized.isSubset(of: seen) else { throw CommandError("Unassigned window") }
    state.relocationSources = state.relocationSources?.filter { seen.contains($0.key) }
    guard state.version == 1, Set(state.visible.values).count == state.visible.count,
      state.visible.values.allSatisfy({ state.spaces[$0] != nil })
    else {
      throw CommandError("Unsupported or damaged desktop state")
    }
    if session.isEmpty || state.session != session {
      state.minimized = []
      state.relocationSources = nil
      state.spaces = state.spaces.mapValues {
        Workspace(
          location: $0.location, lastWorkspace: $0.lastWorkspace, layout: $0.layout,
          masterRatio: $0.masterRatio)
      }
      state.session = session
    }
    return state
  }
}
