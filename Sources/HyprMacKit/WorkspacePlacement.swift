import CoreGraphics

extension Desktop {
  /// Reserve names before creating automatic workspaces. Resolve all moves against one selection.
  mutating func connect(
    _ screens: [String: CGRect], primary: String, native: [String: String],
    rules: [String: WorkspaceRule]
  ) {
    let previousAreas = areas
    let focusedDisplay = active
    reservedWorkspaces = Set(rules.keys)
    connect(screens, native: native)

    let before = self
    var leaving: [String: NativeDesktop] = [:]
    var arriving: [String: String] = [:]
    for (name, rule) in rules.sorted(by: { Workspace.namePrecedes($0.key, $1.key) }) {
      let display = rule.resolve(in: screens, primary: primary).display
      guard let uuid = native[display], let target = areas[display] else { continue }
      let screen = NativeDesktop(display: display, uuid: uuid)
      if let space = before.spaces[name], let source = space.location?.screen {
        guard source.display != display, let front = before.visible[source.display],
          before.spaces[front]?.location?.screen == source,
          screens[source.display] == nil || areas[source.display] != nil
        else { continue }
        for id in space.order + space.floating.keys {
          expectRelocation(id, from: source, to: screen)
        }
        if let origin = previousAreas[source.display] ?? screens[source.display] {
          spaces[name]?.translateFloatingWindows(from: origin, to: target)
        }
        if front == name {
          leaving[source.display] = source
          if arriving[display] == nil || focusedDisplay == source.display {
            arriving[display] = name
          }
          if focusedDisplay == source.display { active = display }
        } else if spaces[front]?.lastWorkspace == name {
          spaces[front]?.lastWorkspace = nil
        }
      }
      spaces[name, default: Workspace(layout: rule.layout)].location =
        WorkspaceLocation(screen: screen, selected: false)
      spaces[name]?.lastWorkspace = nil
    }
    for (display, source) in leaving.sorted(by: { $0.key < $1.key }) {
      let last = before.visible[display].flatMap { before.spaces[$0]?.lastWorkspace }
      vacate(source, last: last, incoming: arriving[display] != nil)
    }
    for (display, name) in arriving { selectWorkspace(name, on: display) }
    let exceptions = rules.flatMap { name, rule -> [Rule] in
      guard let apps = rule.apps, spaces[name]?.appRule != apps else { return [] }
      return apps.precedingRules
    }
    for name in spaces.keys {
      spaces[name]?.configureApps(rules[name]?.apps, exceptions: exceptions)
    }
  }

  /// A simultaneous swap needs no spare workspace on either display.
  private mutating func vacate(_ source: NativeDesktop, last: String?, incoming: Bool) {
    visible[source.display] = nil
    if let last, spaces[last]?.location?.screen == source {
      spaces[last]?.location?.selected = true
      visible[source.display] = last
    } else if !incoming {
      visible[source.display] = workspace(on: source)
    }
  }
}

extension Workspace {
  fileprivate mutating func translateFloatingWindows(from origin: CGRect, to target: CGRect) {
    floating = floating.mapValues {
      $0.offsetBy(dx: target.minX - origin.minX, dy: target.minY - origin.minY)
    }
  }
}
