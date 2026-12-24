import SwiftUI

struct LiveTranscript: View {
  let state: VoiceState
  let width: CGFloat
  let resize: (CGFloat) -> Void
  @State private var displayed = ""
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.accessibilityReduceTransparency) private var opaque

  var body: some View {
    let words = state.dictation.preview
    let visible = reduced || state.dictation.phase == .transcribing ? words : displayed
    TranscriptCard(words: visible, width: width, opaque: opaque)
      .onGeometryChange(for: CGFloat.self) {
        $0.size.height
      } action: { height in
        if height >= TranscriptLines.height(rows: 1) { resize(height) }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: words))
      .task(id: words) {
        let steps = TranscriptLines.steps(from: displayed, to: words, reduced: reduced)
        for step in steps {
          guard !Task.isCancelled else { return }
          displayed = String(step)
          if step.endIndex != words.endIndex {
            try? await Task.sleep(for: .milliseconds(18))
          }
        }
      }
  }
}
