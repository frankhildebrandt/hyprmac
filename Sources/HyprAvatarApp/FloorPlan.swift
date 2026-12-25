import CoreGraphics
import Foundation
import HyprAvatarControl

/// The stage from above in metres. The audience sits at the lower edge.
struct FloorPlan {
  struct Piece: Identifiable {
    let id: String
    let title: String
    let x: Double
    let z: Double
    let yaw: Double
    /// The command that brings it to another mark.
    let command: (_ x: Double, _ z: Double) -> [String]
  }

  /// The figure comes first.
  let pieces: [Piece]
  private let depth: ClosedRange<Double>
  /// The part of the floor on which everything usually stands.
  private static let usualDepth = -2.5...3.5

  init(_ stage: StageActions) {
    pieces = [Self.figure(stage)] + stage.state.props.map { Self.prop($0, stage) }
    let marks = pieces.map(\.z)
    depth =
      min(
        Self.usualDepth.lowerBound, marks.min() ?? 0)...max(
        Self.usualDepth.upperBound, marks.max() ?? 0)
  }

  private var width: Double { Floor.x.upperBound - Floor.x.lowerBound }
  private var length: Double { depth.upperBound - depth.lowerBound }
  /// Width to height, so that a metre is equally long in both directions.
  var aspectRatio: Double { width / length }

  func point(x: Double, z: Double, in size: CGSize) -> CGPoint {
    CGPoint(
      x: (x - Floor.x.lowerBound) / width * size.width,
      y: (z - depth.lowerBound) / length * size.height)
  }

  /// The nearest mark on the plan, rounded to 10 centimetres.
  func mark(at point: CGPoint, in size: CGSize) -> (x: Double, z: Double) {
    let x = point.x / size.width * width + Floor.x.lowerBound
    let z = point.y / size.height * length + depth.lowerBound
    return (
      Self.rounded(min(max(x, Floor.x.lowerBound), Floor.x.upperBound)),
      Self.rounded(min(max(z, depth.lowerBound), depth.upperBound))
    )
  }

  private static func rounded(_ metres: Double) -> Double { (metres * 10).rounded() / 10 }

  /// A small room keeps the figure within its walls.
  private static func figure(_ stage: StageActions) -> Piece {
    let (figure, space) = (stage.state.avatar, stage.state.place.space)
    return Piece(
      id: "", title: stage.figures.first(where: \.isOn)?.title ?? "", x: figure.x, z: figure.z,
      yaw: figure.yaw
    ) { x, z in
      let mark = space?.nearest(x: x, z: z) ?? (x: x, z: z)
      return [AvatarCommand.move.rawValue, String(mark.x), String(mark.z)]
    }
  }

  private static func prop(_ prop: Prop, _ stage: StageActions) -> Piece {
    let title =
      stage.addons.first { $0.id == prop.addon }?.title(for: prop.id, stage.text) ?? prop.id
    return Piece(id: prop.id, title: title, x: prop.x, z: prop.z, yaw: prop.yaw) { x, z in
      [AvatarCommand.setProp.rawValue, #"{"id":"\#(prop.id)","x":\#(x),"z":\#(z)}"#]
    }
  }
}
