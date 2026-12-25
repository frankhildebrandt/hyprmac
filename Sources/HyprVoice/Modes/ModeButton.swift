import HyprConfig
import SwiftUI

/// Shows what happens to the text after the release. A click selects the next mode.
package struct ModeButton: View {
  nonisolated static let width: CGFloat = 104
  let mode: VoiceMode?
  let text: AppText
  let next: (() -> Void)?

  package init(mode: VoiceMode?, text: AppText, next: (() -> Void)?) {
    self.mode = mode
    self.text = text
    self.next = next
  }

  package var body: some View {
    Button {
      next?()
    } label: {
      HStack(spacing: 5) {
        Image(systemName: symbol).font(.system(size: 10, weight: .semibold))
        Text(verbatim: mode.title(text)).lineLimit(1).minimumScaleFactor(0.8)
      }
      .font(.system(size: 12, weight: .medium))
      .foregroundStyle(mode == nil ? .secondary : .primary)
      .padding(.horizontal, 10).frame(width: Self.width, height: 28)
      .background(.primary.opacity(mode == nil ? 0.05 : 0.11), in: Capsule())
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .allowsHitTesting(next != nil)
    .accessibilityLabel(Text(verbatim: text("Mode") + ": " + mode.title(text)))
  }

  private var symbol: String {
    switch mode?.engine {
    case nil: "text.quote"
    case .apple: "wand.and.sparkles"
    case .translate: "character.bubble"
    case .chatgpt: "icloud.fill"
    }
  }
}

extension VoiceMode? {
  /// The catalog translates the built-in titles. Titles from Lua appear as written.
  func title(_ text: AppText) -> String {
    guard let self else { return text("As spoken") }
    return text.callAsFunction(self.title)
  }
}
