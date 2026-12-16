import CoreGraphics

struct NativeDesktop: Codable, Hashable {
  let display: String
  let uuid: String
}

struct WorkspaceLocation: Codable, Equatable {
  let screen: NativeDesktop
  var selected = true
}

extension Desktop {
  mutating func connect(_ screens: [String: CGRect], native: [String: String] = [:]) {
    areas = screens
    let ids = screens.keys.sorted { screens[$0]!.minX < screens[$1]!.minX }
    if screens[active] == nil { active = ids.first ?? "" }
    for id in ids {
      guard let uuid = native[id] else {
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

  func isAvailable(_ workspace: String) -> Bool {
    guard let screen = spaces[workspace]?.location?.screen else { return true }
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

  /// Reconcile Mission Control moves independently of the reported window rectangle.
  mutating func assign(_ id: String, to screen: NativeDesktop, in area: CGRect) {
    guard let source = owner(of: id), spaces[source]?.location?.screen != screen else { return }
    let target = workspace(on: screen)
    transfer(id, from: source, to: target, in: area)
  }

  mutating func transfer(_ id: String, from source: String, to target: String, in area: CGRect) {
    let floating = spaces[source]?.floating[id]
    spaces[source]?.remove(id)
    if let floating {
      spaces[target, default: Workspace()].setFloating(id, frame: floating)
    } else {
      spaces[target, default: Workspace()].insert(id, in: area)
    }
  }

  mutating func workspace(on screen: NativeDesktop) -> String {
    let selected = WorkspaceLocation(screen: screen)
    if let match = spaces.first(where: { $0.value.location == selected }) { return match.key }
    return newWorkspace(at: selected)
  }

  private mutating func newWorkspace(at location: WorkspaceLocation? = nil) -> String {
    var index = 1
    while spaces[String(index)] != nil { index += 1 }
    let name = String(index)
    spaces[name] = Workspace(location: location)
    return name
  }
}
