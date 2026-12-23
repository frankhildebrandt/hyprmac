import HyprConfig
import HyprIPC
import SwiftUI

struct WordDetails: View {
  let word: VoiceWord
  let text: AppText
  var compact = false
  var overridden = false

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        if word.favorite == true {
          Image(systemName: "star.fill").accessibilityLabel(text("Favorite for Groq"))
        }
        Text(verbatim: word.spelling).fontWeight(.semibold)
      }
      HStack(spacing: 8) {
        if overridden {
          Label(text("Overridden"), systemImage: "square.on.square")
            .foregroundStyle(.secondary).fixedSize()
        } else {
          Label(
            word.cloud ? text("Cloud sharing") : text("Local only"),
            systemImage: word.cloud ? "icloud" : "lock"
          )
          .foregroundStyle(word.cloud ? Color.orange : .secondary)
          .fixedSize()
        }
        Text(verbatim: word.bundle == "*" ? text("All apps") : word.bundle)
          .foregroundStyle(.secondary)
      }
      .font(.callout)
      if !word.variants.isEmpty {
        Text(verbatim: word.variants.joined(separator: " · ")).font(.callout)
          .foregroundStyle(.secondary)
      }
    }
    .lineLimit(compact ? 1 : nil)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct WordSharing: View {
  let text: AppText
  @Binding var enabled: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Toggle(isOn: $enabled) {
        Text(verbatim: text("Share this spelling with cloud speech recognition"))
      }
      .toggleStyle(.checkbox)
      Text(
        verbatim: text(
          "Your selected cloud speech provider receives this spelling even if you don’t say it. Variants stay on your Mac."
        )
      )
      .font(.callout).foregroundStyle(enabled ? Color.orange : .secondary)
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}
