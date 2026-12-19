import SwiftUI

struct SampleView: View {
  let look: TerminalAppearance
  let settings: WindowSettings
  @Environment(\.displayScale) private var scale
  @State private var preview = AppearancePreview()
  @State private var sample: AppearancePreview.Image?
  @State private var unavailable = false

  private struct Request: Equatable {
    let appearance: TerminalAppearance
    let scale: Double
  }

  var body: some View {
    ZStack {
      Color(nsColor: .controlBackgroundColor)
      if let sample {
        Image(decorative: sample.backdrop, scale: scale)
          .resizable().opacity(look.opacity)
        Image(decorative: sample.text, scale: scale)
          .resizable().interpolation(.none)
      } else if unavailable {
        Text(settings.text("Preview unavailable")).foregroundStyle(.secondary)
      } else {
        ProgressView().controlSize(.small)
      }
    }
    .frame(width: CGFloat(AppearancePreview.width), height: CGFloat(AppearancePreview.height))
    .clipShape(RoundedRectangle(cornerRadius: 12))
    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.1)))
    .accessibilityLabel(settings.text("Preview"))
    .task(id: Request(appearance: look, scale: scale)) {
      do {
        try await Task.sleep(for: .milliseconds(45))
        let rendered = try await preview.render(look, scale: scale)
        try Task.checkCancellation()
        sample = rendered
      } catch {
        if !Task.isCancelled {
          sample = nil
          unavailable = true
        }
      }
    }
  }
}
