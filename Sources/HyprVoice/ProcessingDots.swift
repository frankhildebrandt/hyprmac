import SwiftUI

package struct ProcessingDots: View {
  let reduced: Bool
  @Environment(\.colorScheme) private var scheme

  package init(reduced: Bool) {
    self.reduced = reduced
  }

  package var body: some View {
    if reduced {
      dots(active: nil)
    } else {
      PhaseAnimator(colors.indices) { active in
        dots(active: active)
      } animation: { _ in
        .easeInOut(duration: 0.36)
      }
    }
  }

  private var colors: [Color] {
    scheme == .light ? [.teal, .blue, .indigo] : [.mint, .cyan, .purple]
  }

  private func dots(active: Int?) -> some View {
    HStack(spacing: 12) {
      ForEach(colors.indices, id: \.self) { index in
        Circle().fill(colors[index]).frame(width: 9, height: 9)
          .opacity(active == nil || index == active ? 1 : 0.4)
      }
    }
    .frame(maxWidth: .infinity)
  }
}
