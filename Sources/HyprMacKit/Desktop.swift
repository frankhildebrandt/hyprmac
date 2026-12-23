import CoreGraphics
import Foundation
import HyprIPC

typealias CommandError = HyprIPC.CommandError

struct Rule: Codable, Equatable {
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

  /// Classify residents after a legacy restore or a newly added app list before new arrivals.
  func orderedForDiscovery<Window>(_ windows: [Window], by id: KeyPath<Window, String>) -> [Window]
  {
    var residents = Set<String>()
    for space in spaces.values where space.appRule != nil {
      residents.formUnion(
        space.order.filter { id in
          guard let app = space.bundles[id] else { return true }
          return app.isException == nil && space.lists(app.bundle)
        })
    }
    return windows.sorted {
      let a = $0[keyPath: id]
      let b = $1[keyPath: id]
      if residents.contains(a) != residents.contains(b) { return residents.contains(a) }
      return a < b
    }
  }

  mutating func discover(
    _ id: String, on display: String, bundle: String, title: String, frame: CGRect, rules: [Rule],
    native: NativeDesktop? = nil
  ) {
    let owner = owner(of: id)
    let known = owner.flatMap { spaces[$0]?.bundles[id] }
    if owner != nil, bundle.isEmpty || known?.isException != nil { return }
    let place = spaces.first { $0.value.lists(bundle) }
    if known != nil, place == nil { return }
    let match = rules.first {
      $0.bundle == bundle && ($0.title.map { title.contains($0) } ?? true)
    }
    let exception = match.map { place?.value.appRule?.precedingRules.contains($0) == true } ?? false
    let app = WindowApp(
      bundle: bundle, isException: place == nil ? nil : exception,
      pendingMatch: place == nil ? match : nil)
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
    let rule = claim == nil ? match : nil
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
