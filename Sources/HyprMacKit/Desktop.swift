import CoreGraphics
import Foundation

struct CommandError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

struct Rule: Codable {
  var bundle: String
  var title: String?
  var workspace: String?
  var floating: Bool?
}

struct Desktop {
  var areas: [String: CGRect] = [:]
  var desktopEdge: (display: String, width: CGFloat)?
  var active = ""
  var hidden: Set<String> = []
  var visible: [String: String] = [:]
  var spaces: [String: Workspace] = [:]

  var name: String { visible[active] ?? "1" }
  var current: Workspace {
    get { spaces[name] ?? Workspace() }
    set { spaces[name] = newValue }
  }

  func owner(of id: String) -> String? {
    spaces.first { $0.value.order.contains(id) || $0.value.floating[id] != nil }?.key
  }

  mutating func discover(
    _ id: String, on display: String, bundle: String, title: String, frame: CGRect, rules: [Rule],
    native: NativeDesktop? = nil
  ) {
    guard owner(of: id) == nil else { return }
    let rule = rules.first { $0.bundle == bundle && ($0.title.map { title.contains($0) } ?? true) }
    guard let area = areas[display],
      let front = native.map({ workspace(on: $0) }) ?? visible[display]
    else { return }
    let target =
      rule?.workspace.flatMap { isAvailable(front) && isAvailable($0) ? $0 : nil } ?? front
    bind(target, like: front)
    if rule?.floating == true {
      spaces[target, default: Workspace()].setFloating(id, frame: frame)
    } else {
      spaces[target, default: Workspace()].insert(id, in: area)
    }
  }

  mutating func add(_ id: String, on display: String) {
    discover(id, on: display, bundle: "", title: "", frame: .zero, rules: [])
  }

  func frames(gap: Double, excluding: Set<String> = [], minimums: [String: CGSize] = [:])
    -> [String: CGRect]
  {
    var result: [String: CGRect] = [:]
    for id in areas.keys {
      if let area = layoutArea(on: id), let name = visible[id], var space = spaces[name] {
        for id in excluding.union(hidden) { space.remove(id) }
        result.merge(space.frames(in: area, gap: gap, minimums: minimums)) { first, _ in first }
      }
    }
    return result
  }

  mutating func execute(_ args: [String], frames: [String: CGRect] = [:]) throws {
    guard let area = areas[active] else { throw CommandError("No display") }
    if args.count == 2, args[0] == "layout.set", let layout = Layout(rawValue: args[1]) {
      current.layout = layout
      return
    }
    if args.count == 2, args[0] == "layout.ratio", let ratio = Double(args[1]),
      (0.1...0.9).contains(ratio)
    {
      if current.layout == .master {
        current.masterRatio = ratio
      } else if case .branch(let horizontal, _, let first, let second) = current.tree {
        current.tree = .branch(horizontal: horizontal, ratio: ratio, first, second)
      } else {
        throw CommandError("No split")
      }
      return
    }
    if args.count == 2, args[0] == "window.focus" {
      let all = (current.order + current.floating.keys.sorted()).filter { !hidden.contains($0) }
      var id = args[1]
      if id == "next", !all.isEmpty {
        let index = current.focus.flatMap { all.firstIndex(of: $0) } ?? -1
        id = all[(index + 1) % all.count]
      }
      guard !hidden.contains(id), let target = owner(of: id) else {
        throw CommandError("Unknown or hidden window")
      }
      try execute(["workspace.focus", target])
      current.focus = id
      return
    }
    if args.count == 6, args[0] == "window.resize", let x = Double(args[2]),
      let y = Double(args[3]),
      let width = Double(args[4]), let height = Double(args[5])
    {
      let id = args[1] == "focused" ? current.focus ?? "" : args[1]
      try resize(id, to: CGRect(x: x, y: y, width: width, height: height), frames: frames)
      return
    }
    if args.count == 4, args[0] == "window.drop", let x = Double(args[2]), let y = Double(args[3]) {
      let id = args[1] == "focused" ? current.focus ?? "" : args[1]
      try drop(id, at: CGPoint(x: x, y: y), frames: frames)
      return
    }
    if args.count == 3, args[0].hasPrefix("window.") {
      let id = args[1] == "focused" ? current.focus ?? "" : args[1]
      guard let source = owner(of: id), var space = spaces[source] else {
        throw CommandError("Unknown window")
      }
      try requireAvailable(source)
      let target = args[2]
      if args[0] == "window.move", !target.isEmpty {
        try requireAvailable(target)
        guard target != source else { return }
        bind(target, like: source)
        transfer(id, from: source, to: target, in: area)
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
    guard args.count == 2, args[0] == "workspace.focus", !args[1].isEmpty else {
      throw CommandError("Invalid command")
    }
    let next = args[1]
    try requireAvailable(next)
    if let display = visible.first(where: { $0.value == next && areas[$0.key] != nil })?.key {
      active = display
    } else {
      if let screen = spaces[next]?.location?.screen { active = screen.display }
      let location = current.location
      spaces[name]?.location?.selected = false
      visible = visible.filter { $0.value != next }
      visible[active] = next
      spaces[next, default: Workspace()].location = location
    }
  }
}
