import SwiftUI

/// The stage from above. Drag the figure or a prop to its mark, or click where the figure should go.
struct FloorPlanView: View {
  let plan: FloorPlan
  let send: ([String]) -> Void
  /// The piece under the pointer and where it is.
  @State private var dragged: (id: String, point: CGPoint)?

  var body: some View {
    GeometryReader { space in
      ZStack {
        grid
        ForEach(plan.pieces.reversed()) { piece($0, in: space.size) }
      }
      .contentShape(.rect)
      .onTapGesture { move(plan.pieces[0], to: $0, in: space.size) }
      .coordinateSpace(.named(Self.space))
    }
    .aspectRatio(plan.aspectRatio, contentMode: .fit)
    .background(Color.holoWall)
    .clipShape(.rect(cornerRadius: 7))
  }

  private static let space = "plan"

  /// A line for every metre from the middle of the stage.
  private var grid: some View {
    HolodeckGrid { size in
      let marks = (-30...30).map { plan.point(x: Double($0), z: Double($0), in: size) }
      return (marks.map { Double($0.x) }, marks.map { Double($0.y) })
    }
  }

  /// A click on a piece does nothing, so that the figure does not walk into a prop.
  private func piece(_ piece: FloorPlan.Piece, in size: CGSize) -> some View {
    let isFigure = piece.id == plan.pieces[0].id
    let point =
      dragged?.id == piece.id
      ? dragged?.point ?? .zero : plan.point(x: piece.x, z: piece.z, in: size)
    return Image(systemName: isFigure ? "location.north.circle.fill" : "cube.fill")
      .font(.system(size: isFigure ? 26 : 18))
      .foregroundStyle(isFigure ? Color.holoInk : .holoProp)
      .shadow(color: isFigure ? .holoLine : .holoProp.opacity(0.6), radius: 6)
      .rotationEffect(.degrees(180 - piece.yaw))
      .overlay(alignment: .top) {
        Text(verbatim: piece.title).font(.caption2).fixedSize().offset(y: isFigure ? 28 : 21)
      }
      .onTapGesture {}
      .position(point)
      .gesture(
        DragGesture(coordinateSpace: .named(Self.space))
          .onChanged { dragged = (piece.id, $0.location) }
          .onEnded {
            dragged = nil
            move(piece, to: $0.location, in: size)
          }
      )
      .accessibilityLabel(piece.title)
  }

  private func move(_ piece: FloorPlan.Piece, to point: CGPoint, in size: CGSize) {
    let mark = plan.mark(at: point, in: size)
    send(piece.command(mark.x, mark.z))
  }
}
