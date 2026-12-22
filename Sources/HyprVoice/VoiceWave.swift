import SwiftUI

struct VoiceWave: View {
  let level: Double
  @Environment(\.accessibilityReduceMotion) private var reduced

  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduced)) { frame in
      let time = frame.date.timeIntervalSinceReferenceDate
      let heights = Waveform.bars(
        level: level, time: time, reduceMotion: reduced)
      VoiceBars(heights: heights, light: false)
    }
    .accessibilityHidden(true)
  }
}

struct VoiceBars: View {
  let heights: [Double]
  let light: Bool

  var body: some View {
    Canvas { context, size in
      let paint = GraphicsContext.Shading.linearGradient(
        Gradient(
          colors: light
            ? [.teal, .blue, .indigo, .purple]
            : [
              Color(red: 0.39, green: 0.97, blue: 0.81), .cyan,
              Color(red: 0.56, green: 0.54, blue: 1),
              Color(red: 0.98, green: 0.54, blue: 0.87),
            ]),
        startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
      var signal = Path()
      let stride = size.width / Double(heights.count)
      for (index, fraction) in heights.enumerated() {
        let height = max(0.1, size.height * fraction - stride * 0.61)
        let x = (Double(index) + 0.5) * stride
        signal.move(to: CGPoint(x: x, y: (size.height - height) / 2))
        signal.addLine(to: CGPoint(x: x, y: (size.height + height) / 2))
      }
      let pen = StrokeStyle(lineWidth: stride * 0.61, lineCap: .round)
      context.drawLayer { glow in
        glow.addFilter(.blur(radius: 5))
        glow.opacity = light ? 0.21 : 0.48
        glow.stroke(signal, with: paint, style: pen)
      }
      context.stroke(signal, with: paint, style: pen)
    }
  }
}
