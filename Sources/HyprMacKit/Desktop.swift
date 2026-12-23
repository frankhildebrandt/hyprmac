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

  mutating func discover(
    _ id: String, on display: String, bundle: String, title: String, frame: CGRect, rules: [Rule],
    native: NativeDesktop? = nil
  ) {
    if let owner = owner(of: id) {
      if !bundle.isEmpty, spaces[owner]?.bundles[id] != bundle {
        spaces[owner]?.bundles[id] = bundle
        spaces[owner]?.arrangeApps()
      }
      return
    }
    let place = spaces.first { $0.value.hasPlace(for: bundle) }
    let preceding = rules.prefix(place?.value.appRule?.ruleIndex ?? rules.count)
    let rule = preceding.first {
      $0.bundle == bundle && ($0.title.map { title.contains($0) } ?? true)
    }
    guard let area = areas[display],
      let front = native.map({ workspace(on: $0) }) ?? visible[display]
    else { return }
    let requested = rule == nil ? place?.key : rule?.workspace
    let target = requested.flatMap { isAvailable(front) && isAvailable($0) ? $0 : nil } ?? front
    bind(target, like: front)
    expectRelocation(
      id, from: spaces[front]?.location?.screen, to: spaces[target]?.location?.screen)
    if !bundle.isEmpty { spaces[target, default: Workspace()].bundles[id] = bundle }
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
      if let area = layoutArea(on: id), let name = visible[id], var space = spaces[name] {
        for id in excluding.union(hidden) { space.remove(id) }
        result.merge(space.frames(in: area, gap: gap, minimums: minimums)) { first, _ in first }
      }
    }
    return result
  }
}
