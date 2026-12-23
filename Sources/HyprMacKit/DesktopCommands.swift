import CoreGraphics

extension Desktop {
  mutating func execute(
    _ args: [String], frames targets: [String: CGRect] = [:], gap: Double = 0,
    minimums: [String: CGSize] = [:], excluding: Set<String> = []
  ) throws {
    guard let area = areas[active] else { throw CommandError("No display") }
    if args.count == 1, let step = WorkspaceStep(rawValue: args[0]) {
      return try navigate(step, excluding: excluding)
    }
    if args.count == 2, args[0] == "workspace.focus", !args[1].isEmpty {
      return try focusWorkspace(args[1])
    }
    let frames = layoutFrames(under: targets, gap: gap, minimums: minimums)
    if args.count == 2, args[0] == "layout.set", let layout = Layout(rawValue: args[1]) {
      current.maximized = false
      current.layout = layout
      return
    }
    if args.count == 2, args[0] == "layout.ratio", let ratio = Double(args[1]),
      (0.1...0.9).contains(ratio)
    {
      if current.layout == .master {
        current.masterRatio = ratio
      } else {
        let missing =
          frames.isEmpty ? hidden.union(excluding) : Set(current.order).subtracting(frames.keys)
        try current.resizeDwindle(excluding: missing) { tree in
          guard case .branch(let horizontal, _, let first, let second, let share) = tree else {
            throw CommandError("No split")
          }
          return .branch(horizontal: horizontal, ratio: ratio, first, second, share: share)
        }
      }
      current.maximized = false
      return
    }
    if args.count == 2, args[0] == "window.focus" {
      try focusWindow(args[1], frames: frames)
      return
    }
    guard args.count >= 2 else { throw CommandError("Invalid command") }
    let id = args[1] == "focused" ? current.focus ?? "" : args[1]
    if args.count == 4, args[0] == "window.resize_step",
      let direction = Direction(rawValue: args[2]), let step = Int(args[3]), step > 1
    {
      try resizeStep(id, direction, by: step, frames: frames)
      return
    }
    if args.count == 6, args[0] == "window.resize", let x = Double(args[2]),
      let y = Double(args[3]),
      let width = Double(args[4]), let height = Double(args[5])
    {
      try resize(id, to: CGRect(x: x, y: y, width: width, height: height), frames: frames)
      return
    }
    if args.count == 4, args[0] == "window.drop", let x = Double(args[2]), let y = Double(args[3]) {
      try drop(id, at: CGPoint(x: x, y: y), frames: frames)
      return
    }
    if args.count == 3, args[0].hasPrefix("window.") {
      guard let source = owner(of: id), var space = spaces[source] else {
        throw CommandError("Unknown window")
      }
      try requireAvailable(source)
      let target = args[2]
      if args[0] == "window.maximize" {
        try maximize(id, in: source, mode: target, frames: frames)
        return
      }
      if args[0] == "window.move_monitor", let direction = Direction(rawValue: target) {
        try moveToMonitor(id, from: source, towards: direction, frames: frames)
        return
      }
      if args[0] == "window.swap", let direction = Direction(rawValue: target) {
        try swapTile(id, in: source, towards: direction, frames: frames)
        return
      }
      if args[0] == "window.move", !target.isEmpty {
        try requireAvailable(target)
        guard target != source else { return }
        bind(target, like: source)
        expectRelocation(
          id, from: space.location?.screen, to: spaces[target]?.location?.screen)
        transfer(id, from: source, to: target, in: layoutArea(for: target) ?? area)
        return
      }
      if args[0] == "window.set_floating", let flag = Bool(target) {
        guard (space.floating[id] != nil) != flag else { return }
        if flag {
          let screen = visible.first { $0.value == source }.flatMap { areas[$0.key] } ?? area
          space.setFloating(
            id, frame: screen.insetBy(dx: screen.width * 0.15, dy: screen.height * 0.15))
        } else {
          space.insert(id, in: area)
        }
        spaces[source] = space
        return
      }
    }
    throw CommandError("Invalid command")
  }
}
