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
  @Environment(\.accessibilityReduceTransparency) private var opaque

  package var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      header
      Text(verbatim: state.caption(text))
        .font(.system(size: state.failure == nil ? 17 : 16, weight: .medium))
        .lineSpacing(2).lineLimit(3).truncationMode(.head)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      footer
    }
    .padding(.horizontal, 21).padding(.vertical, 16)
    .frame(width: Self.size.width, height: Self.size.height)
    .modifier(OverlaySurface(radius: 25, opaque: opaque))
  }

  private var header: some View {
    HStack(spacing: 8) {
      Image(systemName: state.failure != nil ? "exclamationmark.triangle.fill" : "waveform")
        .font(.system(size: 15, weight: .bold))
        .foregroundStyle(state.failure == nil ? Color.accentColor : Color.orange)
      Text(verbatim: state.heading(text)).fontWeight(.semibold).layoutPriority(1)
      if let name = state.target?.name, !name.isEmpty {
        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
        Text(verbatim: name).truncationMode(.tail)
      }
      Spacer(minLength: 0)
      if let model = state.modelDescription(text) {
        let cloud = state.profile?.model.audioProvider != nil || state.usingChatGPT
        HStack(spacing: 5) {
          Image(systemName: cloud ? "icloud.fill" : "lock.fill").font(.system(size: 10))
          Text(verbatim: model)
        }
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(.primary.opacity(0.065), in: Capsule())
        .layoutPriority(1)
      }
    }
    .foregroundStyle(.secondary).font(.system(size: 13)).lineLimit(1)
  }

  private var footer: some View {
    HStack(spacing: 10) {
      if state.pending != nil {
        Text(verbatim: text("Check the text field")).foregroundStyle(.secondary).lineLimit(1)
      }
      Spacer()
      Button {
        send(.cancel)
      } label: {
        Image(systemName: "xmark").fontWeight(.semibold)
          .frame(width: 34, height: 34).background(.primary.opacity(0.075), in: Circle())
      }
      .accessibilityLabel(Text(verbatim: text("Cancel")))
      if let action = state.action {
        Button {
          send(action)
        } label: {
          Text(verbatim: action.title(text)).fontWeight(.semibold).fixedSize()
            .padding(.horizontal, 15).frame(height: 34)
            .foregroundStyle(.white).background(Color.accentColor, in: Capsule())
        }
      }
    }
    .font(.system(size: 13)).buttonStyle(.plain)
  }
}
