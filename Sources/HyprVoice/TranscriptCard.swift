import SwiftUI

package struct TranscriptCard: View {
  let lines: TranscriptLines
  let width: CGFloat
  let opaque: Bool
  @Environment(\.accessibilityReduceMotion) private var reduced

  package init(words: String, width: CGFloat, opaque: Bool) {
    self.lines = TranscriptLines(words, width: width)
    self.width = width
    self.opaque = opaque
  }

  package var body: some View {
    ZStack(alignment: .topLeading) {
      ForEach(lines.rows) { row in
        Text(verbatim: row.text)
          .font(Font(TranscriptLines.font))
          .lineLimit(1).minimumScaleFactor(0.94)
          .frame(maxWidth: .infinity, alignment: .leading)
          .frame(height: TranscriptLines.rowHeight).offset(y: row.y)
          .transition(.opacity)
      }
    }
    .padding(.horizontal, TranscriptLines.inset)
    .frame(width: width, height: lines.height, alignment: .topLeading)
    .animation(reduced ? nil : .smooth(duration: 0.22), value: lines.rows.last?.id)
    .mask {
      if lines.overflows {
        LinearGradient(
          stops: [
            .init(color: .clear, location: 0.035),
            .init(color: .black.opacity(0.08), location: 0.10),
            .init(color: .black, location: 0.32),
          ], startPoint: .top, endPoint: .bottom)
      } else {
        Rectangle()
      }
    }
    .modifier(OverlaySurface(radius: 21, opaque: opaque))
  }
}
