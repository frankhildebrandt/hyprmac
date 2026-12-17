import Foundation

enum WorkspaceStep: String {
  case next = "workspace.next"
  case previous = "workspace.previous"
  case last = "workspace.last"
}

extension Workspace {
  static func namePrecedes(_ lhs: String, _ rhs: String) -> Bool {
    lhs.compare(rhs, options: [.numeric, .forcedOrdering]) == .orderedAscending
  }

  fileprivate func preferredFocus(excluding unavailable: Set<String>) -> String? {
    if let focus, !unavailable.contains(focus) { return focus }
    return order.last { !unavailable.contains($0) }
      ?? floating.keys.filter { !unavailable.contains($0) }.min()
  }
}

extension Desktop {
  /// Keep the current name as the starting point even when its last window has left.
  func workspaceTargets(excluding: Set<String>) -> [WorkspaceStep: String] {
    let unavailable = excluding.union(hidden)
    let source = current
    var targets: [WorkspaceStep: String] = [:]
    var names = [name]
    for (key, space) in spaces
    where space.location?.screen == source.location?.screen && !visible.values.contains(key) {
      if key == source.lastWorkspace { targets[.last] = key }
      if space.preferredFocus(excluding: unavailable) != nil { names.append(key) }
    }
    names.sort(by: Workspace.namePrecedes)
    if names.count > 1, let index = names.firstIndex(of: name) {
      targets[.next] = names[(index + 1) % names.count]
      targets[.previous] = names[(index + names.count - 1) % names.count]
    }
    return targets
  }

  mutating func navigate(_ step: WorkspaceStep, excluding: Set<String>) throws {
    guard let next = workspaceTargets(excluding: excluding)[step] else { return }
    try focusWorkspace(next)
    if let id = current.preferredFocus(excluding: excluding.union(hidden)) { current.focus = id }
  }

  /// Only a change of selection updates the history of the destination display.
  mutating func focusWorkspace(_ next: String) throws {
    try requireAvailable(next)
    if let display = visible.first(where: { $0.value == next && areas[$0.key] != nil })?.key {
      active = display
      return
    }
    if let screen = spaces[next]?.location?.screen { active = screen.display }
    selectWorkspace(next, on: active)
  }

  mutating func selectWorkspace(_ next: String, on display: String) {
    let previous = visible[display]
    if let previous {
      spaces[next, default: Workspace()].location = spaces[previous]?.location
      spaces[previous]?.location?.selected = false
      spaces[previous]?.lastWorkspace = nil
    } else {
      spaces[next]?.location?.selected = true
    }
    visible = visible.filter { $0.value != next }
    visible[display] = next
    spaces[next]?.lastWorkspace = previous
  }
}
