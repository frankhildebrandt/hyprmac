import HyprAvatarControl

/// Who takes which space on the stage.
extension StageState {
  /// Remember the size of an add-on. Its props without a chosen position move to a free spot, one after the other, and
  /// the others make way for a wide figure.
  mutating func measure(_ source: String, _ box: Box) {
    for index in props.indices where props[index].source == source {
      if props[index].measure(box) { free(index) }
    }
    guard figure.source == source else { return }
    figure.box = box
    for index in props.indices where props[index].body?.overlaps(body) == true { free(index) }
  }

  /// Another copy of the same add-on may already be measured.
  mutating func settle(_ index: Int) {
    let source = props[index].source
    guard let box = props.lazy.compactMap({ $0.size(of: source) }).first else { return }
    if props[index].measure(box) { free(index) }
  }

  /// Props whose position nobody has chosen leave the space of the display.
  mutating func makeWay() {
    guard let space = display.map(space(of:)) else { return }
    for index in props.indices where props[index].body?.overlaps(space) == true { free(index) }
  }

  private mutating func free(_ index: Int) {
    let others = props.indices.filter { $0 != index }.compactMap { props[$0].body }
    let taken = others + [body] + [display.map(space(of:))].compactMap(\.self)
    props[index].move(to: FreeSpot(beside: avatar.x, in: place.space, taken: taken))
  }

  /// A new display opens where props take less space.
  var freeSide: Display.Side { crowd(on: .right) > crowd(on: .left) ? .left : .right }

  /// The ground that props take on this side, or their number as long as nobody has measured them.
  private func crowd(on side: Display.Side) -> Double {
    let space = space(of: Display(source: "", side: side))
    return props.reduce(0) { sum, prop in
      let isHere = (prop.x < 0) == (side == .left)
      return sum + (prop.body?.sharedGround(with: space) ?? (isHere ? 1 : 0))
    }
  }

  /// How far the figure reaches to its sides, as soon as the stage has measured it.
  private var reach: Double {
    figure.box.map { max(abs($0.x.lowerBound), abs($0.x.upperBound)) } ?? 0
  }

  /// The display stands further away from a figure with a desk.
  private func space(of display: Display) -> Box {
    display.space(beside: avatar, further: max(0, reach - Display.usualReach))
  }

  /// The figure with its arms, or with the furniture that it brings along.
  private var body: Box {
    return Box(
      x: avatar.x, y: 0, z: avatar.z, width: max(1, 2 * reach), height: 1.6, depth: 0.6)
  }

  /// The names of all pairs that stand in each other.
  var overlaps: [[String]] {
    let bodies =
      [(figure.addon, body)] + props.compactMap { prop in prop.body.map { (prop.id, $0) } }
    return bodies.indices.flatMap { index in
      bodies.dropFirst(index + 1).filter { $0.1.overlaps(bodies[index].1) }
        .map { [bodies[index].0, $0.0] }
    }
  }
}

extension Display {
  /// A figure that reaches further moves the display.
  fileprivate static let usualReach = 0.52

  /// The display and everything in front of it, so that nothing hides the slide. This is its place in a wide window. In
  /// a tall one it hangs above the figure, but props would jump if their place depended on the size of the window. The
  /// numbers follow sizes in AvatarStage/src/display/layout.mjs.
  fileprivate func space(beside figure: StageState.Presenter, further: Double) -> Box {
    let (usual, back) =
      switch size ?? .normal {
      case .normal: (2.9, 0.4)
      case .large: (5.2, 1.1)
      case .cinema: (8.0, 1.8)
      }
    let width = usual + further
    let middle = figure.x + (side == .left ? -width : width) / 2
    return Box(x: middle, y: 0, z: figure.z + 5 - back, width: width, height: 5, depth: 10)
  }
}
