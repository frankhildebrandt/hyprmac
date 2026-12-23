extension Workspace {
  /// A restored tree can still carry row dividers even after the Lua declaration was removed.
  mutating func configureApps(_ rule: WorkspaceApps?) {
    let previous = appRule
    appRule = rule
    guard rule == nil || previous?.rows != rule?.rows else { return }
    if let rule {
      for (id, app) in bundles where lists(app.bundle) {
        if let match = app.pendingMatch, rule.precedingRules.contains(match) {
          bundles[id] = WindowApp(bundle: app.bundle, isException: true)
        }
      }
    }
    arrangeApps()
  }

  /// The Dwindle tree keeps each placed window before its siblings in the overflow area.
  /// Master can reorder its own list without changing that choice.
  private var occupiedRows: [(ids: [String], weight: Double)] {
    guard let appRule, let tree else { return [] }
    var first: [String: String] = [:]
    for id in tree.ids {
      if let bundle = bundles[id]?.place, first[bundle] == nil { first[bundle] = id }
    }
    return appRule.rows.compactMap { row in
      let ids = row.apps.compactMap { first[$0] }
      return ids.isEmpty ? nil : (ids, row.weight)
    }
  }

  var insertionTarget: String? {
    let fixed = Set(occupiedRows.flatMap(\.ids))
    if let focus, order.contains(focus), !fixed.contains(focus) { return focus }
    return order.last { !fixed.contains($0) } ?? tree?.ids.last
  }

  func canReorder(_ id: String, with target: String) -> Bool {
    layout != .dwindle || !occupiedRows.contains { $0.ids.contains(id) || $0.ids.contains(target) }
  }

  /// Project a temporary absence without promoting another window of the same app.
  func excluding(_ ids: Set<String>) -> Workspace {
    guard !ids.isEmpty else { return self }
    var visible = self
    let projectsRows = layout == .dwindle && appRule != nil && !ids.isDisjoint(with: order)
    if projectsRows {
      let placed = Set(occupiedRows.flatMap(\.ids))
      visible.bundles = bundles.filter { placed.contains($0.key) }
    }
    for id in ids { visible.remove(id) }
    if projectsRows, let tree, tree != tree.defaults, let projected = visible.tree {
      visible.tree = AppRowResize(from: tree.defaults, to: tree).applying(to: projected.defaults)
    }
    return visible
  }

  mutating func arrangeApps() {
    let occupied = occupiedRows
    guard let scale = occupied.map(\.weight).max() else {
      tree = tree?.ungrouped
      return
    }
    var rows = occupied.compactMap { row -> (Split, Double)? in
      guard let tiles = Split.join(row.ids.map { (.leaf($0), 1) }, horizontal: true) else {
        return nil
      }
      return (tiles, max(Double.ulpOfOne, row.weight / scale))
    }
    let placed = Set(occupied.flatMap(\.ids))
    if let rest = tree?.removing(where: placed.contains) {
      let mean = rows.reduce(0) { $0 + $1.1 } / Double(rows.count)
      rows.append((rest.ungrouped, mean))
    }
    let next = Split.join(rows, horizontal: false)
    if tree?.defaults != next { tree = next }
  }
}

extension Split {
  fileprivate var ungrouped: Split {
    guard case .branch(let horizontal, let ratio, let a, let b, .some) = self else { return self }
    return .branch(
      horizontal: horizontal, ratio: min(0.9, max(0.1, ratio)), a.ungrouped, b.ungrouped)
  }

  fileprivate var defaults: Split {
    guard case .branch(let horizontal, _, let a, let b, let share?) = self else {
      return self
    }
    return .branch(
      horizontal: horizontal, ratio: share.ratio, a.defaults, b.defaults, share: share)
  }

  fileprivate static func join(_ parts: [(Split, Double)], horizontal: Bool) -> Split? {
    guard var (tree, total) = parts.last else { return nil }
    for (gaps, (first, weight)) in parts.dropLast().reversed().enumerated() {
      total += weight
      let share = Share(ratio: weight / total, trailingGaps: gaps)
      tree = .branch(horizontal: horizontal, ratio: share.ratio, first, tree, share: share)
    }
    return tree
  }
}
