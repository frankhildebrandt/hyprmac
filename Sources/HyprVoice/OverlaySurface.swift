import SwiftUI

/// A tint and hairline over the window's native background material.
struct OverlaySurface: ViewModifier {
  let radius: CGFloat
  let opaque: Bool
  @Environment(\.colorScheme) private var scheme

  func body(content: Content) -> some View {
    let light = scheme == .light
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    content
      .background {
        shape.fill(Color(white: light ? 0.985 : 0.092).opacity(opaque ? 1 : 0.49))
        shape.fill(
          LinearGradient(
            colors: [.white.opacity(light ? 0.21 : 0.042), .clear],
            startPoint: .top, endPoint: .bottom))
      }
      .overlay {
        shape.strokeBorder(
          LinearGradient(
            colors: light
              ? [.black.opacity(0.10), .black.opacity(0.16)]
              : [.white.opacity(0.29), .white.opacity(0.12)],
            startPoint: .topLeading, endPoint: .bottomTrailing),
          lineWidth: 0.75)
      }
  }
}
