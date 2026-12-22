import HyprConfig
import HyprIPC
import SwiftUI

package struct VoiceHUD: View {
  let state: VoiceState
  let text: AppText
  let send: (VoiceCommand) -> Void
  package init(state: VoiceState, text: AppText, send: @escaping (VoiceCommand) -> Void) {
    self.state = state
    self.text = text
    self.send = send
  }

  static let size = CGSize(width: 488, height: 168)
  static let mint = Color(red: 0.39, green: 0.97, blue: 0.81)
  private var active: Bool { state.dictation.phase != .idle }
  private var tint: Color { state.failure == nil ? Self.mint : .orange }

  package var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      header
      Text(verbatim: state.caption(text))
        .font(.system(size: state.failure == nil ? 18 : 16, weight: .medium, design: .rounded))
        .foregroundStyle(.white.opacity(state.words.isEmpty && active ? 0.72 : 0.96))
        .lineSpacing(2).lineLimit(2).truncationMode(.head)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      footer
    }
    .padding(.horizontal, 21).padding(.vertical, 16)
    .frame(width: Self.size.width, height: Self.size.height)
    .background {
      ZStack {
        Color(red: 0.058, green: 0.069, blue: 0.117)
        RadialGradient(
          colors: [tint.opacity(0.13), .clear], center: .topLeading,
          startRadius: 0, endRadius: 295)
        RadialGradient(
          colors: [.indigo.opacity(0.29), .clear], center: .bottomTrailing,
          startRadius: 0, endRadius: 340)
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 25, style: .continuous)
        .strokeBorder(
          LinearGradient(
            colors: [
              tint.opacity(0.64), .white.opacity(0.16),
              .purple.opacity(0.56),
            ], startPoint: .topLeading, endPoint: .bottomTrailing))
    }
    .environment(\.colorScheme, .dark)
  }

  private var header: some View {
    HStack(spacing: 8) {
      Image(systemName: state.failure != nil ? "exclamationmark.triangle.fill" : "waveform")
        .font(.system(size: 15, weight: .bold)).foregroundStyle(tint)
      Text(verbatim: state.heading(text)).fontWeight(.semibold).foregroundStyle(tint)
        .layoutPriority(1)
      if let name = state.target?.name, !name.isEmpty {
        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
        Text(verbatim: name).truncationMode(.tail)
      }
      Spacer(minLength: 0)
      if let profile = state.profile {
        let cloud = profile.model.audioProvider != nil || state.usingChatGPT
        let name = profile.model == .openaiLive ? "OpenAI Live" : profile.model.name(text)
        let model = name + (state.usingChatGPT ? " + ChatGPT" : "")
        HStack(spacing: 5) {
          Image(systemName: cloud ? "icloud.fill" : "lock.fill").font(.system(size: 10))
          Text(verbatim: model + " · " + profile.languageCode.uppercased())
        }
        .foregroundStyle(cloud ? Color.orange : Color.white.opacity(0.87))
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(.white.opacity(0.09), in: Capsule())
        .fixedSize()
      }
    }
    .foregroundStyle(.white.opacity(0.7)).font(.system(size: 13)).lineLimit(1)
  }

  private var footer: some View {
    HStack(spacing: 10) {
      if active {
        TimelineView(.periodic(from: state.started, by: 1)) { frame in
          let total = max(0, Int(frame.date.timeIntervalSince(state.started)))
          Text(verbatim: String(format: "%d:%02d", total / 60, total % 60))
            .monospacedDigit().foregroundStyle(.white.opacity(0.78))
        }
        .fixedSize()
        VoiceWave(level: state.level, processing: state.dictation.phase == .transcribing)
          .frame(height: 37).padding(.horizontal, 4)
      } else {
        Text(verbatim: state.pending == nil ? "" : text("Check the text field"))
          .foregroundStyle(.white.opacity(0.76)).lineLimit(1)
        Spacer()
      }
      Button {
        send(.cancel)
      } label: {
        Image(systemName: "xmark").fontWeight(.semibold)
          .frame(width: 34, height: 34).background(.white.opacity(0.10), in: Circle())
      }
      .accessibilityLabel(Text(verbatim: text("Cancel")))
      if let action = state.action {
        Button {
          send(action)
        } label: {
          Text(verbatim: action.title(text)).fontWeight(.semibold).fixedSize()
            .padding(.horizontal, 15).frame(height: 34)
            .foregroundStyle(Color.black.opacity(0.88)).background(Self.mint, in: Capsule())
        }
      }
    }
    .font(.system(size: 13)).buttonStyle(.plain)
  }
}
