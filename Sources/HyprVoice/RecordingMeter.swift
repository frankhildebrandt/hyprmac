import HyprConfig
import SwiftUI

struct LiveMeter: View {
  let state: VoiceState
  let text: AppText
  let nextMode: () -> Void
  @Environment(\.accessibilityReduceTransparency) private var opaque

  var body: some View {
    TimelineView(.periodic(from: state.started, by: 1)) { frame in
      RecordingMeter(
        time: state.recordingTime(at: frame.date), trace: state.trace,
        processing: state.dictation.phase == .transcribing, opaque: opaque,
        mode: state.modes.isEmpty
          ? nil
          : ModeButton(mode: state.mode, text: text, next: state.canChangeMode ? nextMode : nil))
    }
    .accessibilityLabel(Text(verbatim: state.heading(text)))
  }
}

package struct RecordingMeter: View {
  let time: String
  let trace: VoiceTrace
  let processing: Bool
  let opaque: Bool
  let mode: ModeButton?
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.colorScheme) private var scheme

  package init(
    time: String, trace: VoiceTrace, processing: Bool, opaque: Bool, mode: ModeButton? = nil
  ) {
    self.time = time
    self.trace = trace
    self.processing = processing
    self.opaque = opaque
    self.mode = mode
  }

  package var body: some View {
    HStack(spacing: 17) {
      Text(verbatim: time)
        .font(.system(size: 17, weight: .semibold, design: .rounded)).monospacedDigit()
        .fixedSize()
      Group {
        if processing {
          ProcessingDots(reduced: reduced)
        } else {
          VoiceBars(heights: heights, light: scheme == .light)
        }
      }
      .frame(height: 32)
      .accessibilityHidden(true)
      if let mode { mode.padding(.trailing, -8) }
    }
    .padding(.horizontal, 21)
    .frame(idealWidth: width, maxWidth: width)
    .frame(height: OverlayPlacement.meterSize.height)
    .modifier(OverlaySurface(radius: 27, opaque: opaque))
  }

  private var width: CGFloat { OverlayPlacement.meterWidth(modes: mode != nil) }

  private var heights: [Double] {
    if reduced {
      return Waveform.bars(level: trace.levels.last ?? 0, time: 0, reduceMotion: true)
    }
    return trace.levels.map { 0.085 + min(1, max(0, $0)) * 0.915 }
  }
}
