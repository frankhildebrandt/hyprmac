import CoreGraphics
import Foundation

enum Layout: String, Codable, CaseIterable { case dwindle, master }

/// Window rules match at discovery time. A later title change must not undo their decision.
struct WindowApp: Codable, Equatable {
  private enum CodingKeys: String, CodingKey { case bundle, isException }
  let bundle: String
  /// Nil until this bundle is covered by an app list for the first time.
  let isException: Bool?
  var pendingMatch: Rule?
  var place: String? { isException == true ? nil : bundle }
}

struct Workspace: Codable, Equatable {
  /// Persist selection and layout without temporary maximization.
  private enum CodingKeys: String, CodingKey {
    case location, lastWorkspace, layout, masterRatio, stackWeights, focus, tree, order, floating
    case appBundles
  }

  var location: WorkspaceLocation?
  var lastWorkspace: String?
  var layout = Layout.dwindle
  var masterRatio = 0.55
  var stackWeights: [String: CGFloat]?
  var focus: String? {
    didSet { if oldValue != focus { maximized = false } }
  }
  var maximized = false
  var maximizedWindow: String? { maximized ? focus : nil }
  var tree: Split?
  var order: [String] = []
  var floating: [String: CGRect] = [:]
  var appRule: WorkspaceApps?
  var appBundles: [String: WindowApp]?
  var bundles: [String: WindowApp] {
    get { appBundles ?? [:] }
    set { appBundles = newValue.isEmpty ? nil : newValue }
  }

  func lists(_ bundle: String) -> Bool {
    appRule?.rows.contains { $0.apps.contains(bundle) } == true
  }

  func hasTile(for bundle: String) -> Bool {
    order.contains { bundles[$0]?.place == bundle }
  }

  mutating func remove(_ id: String) {
    removeTile(id)
    bundles[id] = nil
    floating[id] = nil
    if focus == id { focus = order.last ?? floating.keys.sorted().first }
  }

  private mutating func removeTile(_ id: String) {
    guard let index = order.firstIndex(of: id) else { return }
    tree = tree?.removing(id)
    order.remove(at: index)
    stackWeights?[id] = nil
    arrangeApps()
  }

  mutating func setFloating(_ id: String, frame: CGRect) {
    removeTile(id)
    floating[id] = frame
    maximized = false
    focus = id
  }

  mutating func insert(_ id: String, in area: CGRect) {
    guard !order.contains(id) else { return }
    floating[id] = nil
    if let target = insertionTarget, let tree {
      self.tree = tree.inserting(id, beside: target, in: area)
    } else {
      tree = .leaf(id)
    }
    order.append(id)
    focus = id
    arrangeApps()
  }

  func frames(in area: CGRect, gap: Double, minimums: [String: CGSize] = [:]) -> [String: CGRect] {
    let inset = min(gap, min(area.width, area.height) / 4)
    let inner = area.insetBy(dx: inset, dy: inset)
    var frames = tiles(in: inner, gap: gap, minimums: minimums)
    for (id, frame) in floating { frames[id] = frame.fitting(area) }
    if maximized, let focus, frames[focus] != nil { frames[focus] = inner }
    return frames
  }

  private func tiles(in inner: CGRect, gap: Double, minimums: [String: CGSize]) -> [String: CGRect]
  {
    if layout == .master, order.count > 1 {
      let stack = MasterStack(
        ids: order.dropFirst(), minimums: minimums, weights: stackWeights ?? [:])
      let primary = order[0]
      let (master, rest) = stack.split(
        inner, gap: gap, ratio: masterRatio, master: minimums[primary] ?? .zero)
      var frames = stack.frames(in: rest, gap: gap)
      frames[primary] = master
      return frames
    }
    return tree?.frames(in: inner, gap: gap, minimums: minimums) ?? [:]
  }
}
