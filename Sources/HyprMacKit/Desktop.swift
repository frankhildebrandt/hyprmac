import CoreGraphics
import Foundation
import HyprIPC

typealias CommandError = HyprIPC.CommandError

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
  var reservedWorkspaces = Set<String>()
  var relocationSources: [String: NativeDesktop] = [:]

  var name: String { visible[active] ?? "1" }
  var current: Workspace {
    get { spaces[name] ?? Workspace() }
    set { spaces[name] = newValue }
  }

  func owner(of id: String) -> String? {
    spaces.first { $0.value.order.contains(id) || $0.value.floating[id] != nil }?.key
  }

  func layoutArea(for workspace: String) -> CGRect? {
    guard let display = spaces[workspace]?.location?.screen.display else { return nil }
    return layoutArea(on: display)
  }

  /// Older snapshots have window IDs but no bundle IDs. Identify residents before new arrivals.
  func orderedForDiscovery<Window>(_ windows: [Window], by id: KeyPath<Window, String>) -> [Window]
  {
    var restored = Set<String>()
    for space in spaces.values where space.appRule != nil {
      restored.formUnion(space.order.filter { space.bundles[$0] == nil })
    }
    return windows.sorted {
      let a = $0[keyPath: id]
      let b = $1[keyPath: id]
      if restored.contains(a) != restored.contains(b) { return restored.contains(a) }
      return a < b
    }
  }

  mutating func discover(
    _ id: String, on display: String, bundle: String, title: String, frame: CGRect, rules: [Rule],
    native: NativeDesktop? = nil
  ) {
    let owner = owner(of: id)
    if let owner, bundle.isEmpty || spaces[owner]?.bundles[id] != nil { return }
    let place = spaces.first { $0.value.lists(bundle) }
    let match = rules.firstIndex {
      $0.bundle == bundle && ($0.title.map { title.contains($0) } ?? true)
    }
    let exception = match.map { $0 < (place?.value.appRule?.ruleIndex ?? 0) } ?? false
    let app = WindowApp(bundle: bundle, isException: exception)
    if let owner {
      spaces[owner]?.bundles[id] = app
      spaces[owner]?.arrangeApps()
      return
    }
    guard let area = areas[display],
      let front = native.map({ workspace(on: $0) }) ?? visible[display]
    else { return }
    func available(_ name: String) -> String? {
      isAvailable(front) && isAvailable(name) ? name : nil
    }
    let claim = place.flatMap {
      exception || $0.value.hasTile(for: bundle) ? nil : available($0.key)
    }
    let rule = claim == nil ? match.map { rules[$0] } : nil
    let target = claim ?? rule?.workspace.flatMap(available) ?? front
    bind(target, like: front)
    expectRelocation(
      id, from: spaces[front]?.location?.screen, to: spaces[target]?.location?.screen)
    if !bundle.isEmpty { spaces[target, default: Workspace()].bundles[id] = app }
    if rule?.floating == true {
      spaces[target, default: Workspace()].setFloating(id, frame: frame)
    } else {
      let destination = layoutArea(for: target) ?? area
      spaces[target, default: Workspace()].insert(id, in: destination)
    }
  }

  mutating func add(_ id: String, on display: String) {
    discover(id, on: display, bundle: "", title: "", frame: .zero, rules: [])
  }

  func activeTiles(in frames: [String: CGRect]) -> Set<String> {
    Set(visible.values.flatMap { spaces[$0]?.order ?? [] }).intersection(frames.keys)
  }

  func frames(gap: Double, excluding: Set<String> = [], minimums: [String: CGSize] = [:])
    -> [String: CGRect]
  {
    var result: [String: CGRect] = [:]
    for id in areas.keys {
      if let area = layoutArea(on: id), let name = visible[id],
        let space = spaces[name]?.excluding(excluding.union(hidden))
      {
        result.merge(space.frames(in: area, gap: gap, minimums: minimums)) { first, _ in first }
      }
    }
    return result
  }
}
