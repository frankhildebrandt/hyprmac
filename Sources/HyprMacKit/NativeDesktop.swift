import CoreGraphics

struct NativeDesktop: Codable, Hashable {
  let display: String
  let uuid: String
}

struct WorkspaceLocation: Codable, Equatable {
  var screen: NativeDesktop
  var selected = true
}

extension Desktop {
  mutating func connect(_ screens: [String: CGRect], native: [String: String]? = nil) {
    areas = screens.filter { native == nil || native?[$0.key] != nil }
    let ids = areas.keys.sorted { screens[$0]!.minX < screens[$1]!.minX }
    if areas[active] == nil { active = ids.first ?? "" }
    for id in ids {
      guard let uuid = native?[id] else {
        if visible[id] == nil { visible[id] = newWorkspace() }
        continue
      }
      let screen = NativeDesktop(display: id, uuid: uuid)
      if let name = visible[id], spaces[name]?.location == nil {
        spaces[name]?.location = WorkspaceLocation(screen: screen)
      }
      visible[id] = workspace(on: screen)
    }
  }

  /// Drop stale geometry when a display leaves, resizes or changes its visible desktop.
  func departingWindows(from previous: Desktop) -> Set<String> {
    var ids = Set<String>()
    for (display, area) in previous.areas {
      guard let name = previous.visible[display], let space = previous.spaces[name],
        areas[display] != area || visible[display] != name
      else { continue }
      ids.formUnion(space.order)
      ids.formUnion(space.floating.keys)
    }
    return ids
  }

  /// Release empty workspaces after a Space is deleted, but keep disconnected displays.
  mutating func retireMissingDesktops(_ available: [String: Set<String>]) {
    for (name, space) in spaces {
      guard let screen = space.location?.screen, let uuids = available[screen.display],
        !uuids.contains(screen.uuid), space.order.isEmpty, space.floating.isEmpty
      else { continue }
      spaces[name]?.location = nil
    }
  }

  func isAvailable(_ workspace: String) -> Bool {
    guard let screen = spaces[workspace]?.location?.screen else {
      return !reservedWorkspaces.contains(workspace)
    }
    guard areas[screen.display] != nil, let front = visible[screen.display] else { return false }
    return spaces[front]?.location?.screen == screen
  }

  mutating func bind(_ name: String, like source: String) {
    guard spaces[name]?.location == nil, let screen = spaces[source]?.location?.screen else {
      return
    }
    spaces[name, default: Workspace()].location = WorkspaceLocation(screen: screen, selected: false)
  }

  func requireAvailable(_ workspace: String) throws {
    guard isAvailable(workspace) else {
      throw CommandError("Workspace belongs to an inactive macOS desktop")
    }
  }

  mutating func expectRelocation(
    _ id: String, from source: NativeDesktop?, to target: NativeDesktop?
  ) {
    let origin = relocationSources[id] ?? source
    relocationSources[id] = origin == target ? nil : origin
  }

  /// Ignore the pre-move membership only until the destination or another Space is observed.
  mutating func assign(_ id: String, to screen: NativeDesktop, in area: CGRect) {
    guard let source = owner(of: id) else { return }
    if relocationSources[id] == screen, spaces[source]?.location?.screen != screen { return }
    relocationSources[id] = nil
    guard spaces[source]?.location?.screen != screen else { return }
    if spaces[source]?.location == nil, !visible.values.contains(source) {
      spaces[source]?.location = WorkspaceLocation(screen: screen, selected: false)
      return
    }
    let target = workspace(on: screen)
    transfer(id, from: source, to: target, in: area)
  }

  mutating func transfer(_ id: String, from source: String, to target: String, in area: CGRect) {
    let floating = spaces[source]?.floating[id]
    let bundle = spaces[source]?.bundles[id]
    spaces[source]?.remove(id)
    spaces[target, default: Workspace()].bundles[id] = bundle
    if let floating {
      spaces[target, default: Workspace()].setFloating(id, frame: floating)
    } else {
      spaces[target, default: Workspace()].insert(id, in: area)
    }
  }

  func selectedWorkspace(on screen: NativeDesktop) -> String? {
    spaces.first { $0.value.location == WorkspaceLocation(screen: screen) }?.key
  }

  mutating func workspace(on screen: NativeDesktop) -> String {
    if let name = selectedWorkspace(on: screen) { return name }
    return newWorkspace(at: WorkspaceLocation(screen: screen))
  }

  private mutating func newWorkspace(at location: WorkspaceLocation? = nil) -> String {
    var index = 1
    while spaces[String(index)] != nil || reservedWorkspaces.contains(String(index)) { index += 1 }
    let name = String(index)
    spaces[name] = Workspace(location: location)
    return name
  }
}
