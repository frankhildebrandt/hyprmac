import SwiftUI

/// The colours of the empty holodeck and its glass cards, the same as in AvatarStage.
extension Color {
  static let holoWall = Color(hex: 0x06243A)
  static let holoLine = Color(hex: 0x46D6FF)
  static let holoInk = Color(hex: 0xF3F9FD)
  static let holoSoft = Color(hex: 0x9DB4C6)
  /// Text on a surface that glows in the colour of the lines.
  static let holoDark = Color(hex: 0x04202C)
  static let holoProp = Color(hex: 0xFFC857)
  static let holoError = Color(hex: 0xFF6B81)

  fileprivate init(hex: Int) {
    self.init(
      red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255)
  }
}

extension ShapeStyle where Self == LinearGradient {
  /// The dark glass of a card. The grid shines through a little.
  static var holoGlass: LinearGradient {
    LinearGradient(
      colors: [Color(hex: 0x0D2436).opacity(0.9), Color(hex: 0x060F18).opacity(0.94)],
      startPoint: .topTrailing, endPoint: .bottomLeading)
  }
}

/// Glowing lines with a bright point at every crossing.
struct HolodeckGrid: View {
  /// Where the lines are in a space of this size.
  let lines: (CGSize) -> (x: [Double], y: [Double])

  var body: some View {
    Canvas { context, size in
      let (columns, rows) = lines(size)
      var grid = Path()
      var crossings = Path()
      for x in columns {
        grid.addLines([CGPoint(x: x, y: 0), CGPoint(x: x, y: size.height)])
        for y in rows {
          crossings.addEllipse(in: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4))
        }
      }
      for y in rows { grid.addLines([CGPoint(x: 0, y: y), CGPoint(x: size.width, y: y)]) }
      context.stroke(grid, with: .color(.holoLine.opacity(0.08)), lineWidth: 4)
      context.stroke(grid, with: .color(.holoLine.opacity(0.38)), lineWidth: 0.8)
      context.fill(crossings, with: .color(.holoLine.opacity(0.8)))
    }
    .accessibilityHidden(true)
  }
}

/// The wall of the empty holodeck.
struct HolodeckWall: View {
  private static let step = 54.0

  var body: some View {
    HolodeckGrid { size in
      (
        Array(stride(from: Self.step / 2, to: size.width, by: Self.step)),
        Array(stride(from: Self.step / 2, to: size.height, by: Self.step))
      )
    }
    .background(Color.holoWall)
  }
}
