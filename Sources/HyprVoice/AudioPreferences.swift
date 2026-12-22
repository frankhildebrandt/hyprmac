import HyprConfig
import SwiftUI

struct AudioPreferences: View {
  @Bindable var setup: VoiceSetup
  private var text: AppText { setup.text }
  private var level: Binding<Double> {
    Binding(
      get: { setup.effective.profile(for: "").playbackVolume },
      set: { setup.overrides.playbackVolume = $0 })
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 13) {
      Text(verbatim: text("Playback during recording")).font(.headline)
      VStack(spacing: 0) {
        let mode = setup.settings.profile(for: "").playback
        choice(
          nil, symbol: "doc.text", title: "Lua · " + label(mode),
          help: text("Use the default and any per-app rules in Lua."))
        Divider()
        choice(
          .off, symbol: "speaker.wave.2", title: label(.off),
          help: text("Leave music and videos as they are."))
        Divider()
        choice(
          .lower, symbol: "speaker.wave.1", title: label(.lower),
          help: text("Lower the current output volume until you release the key."))
        Divider()
        choice(
          .pause, symbol: "pause.fill", title: label(.pause),
          help: text(
            "Pause via Mac media controls. If the player status is unclear, lower the volume instead."
          ))
      }
      .padding(.horizontal, 14)
      .background(.primary.opacity(0.046), in: .rect(cornerRadius: 16))

      if setup.overrides.playback != .off {
        VStack(spacing: 7) {
          HStack {
            Text(verbatim: text("Volume when lowered")).fontWeight(.medium)
            Spacer()
            Button {
              setup.overrides.playbackVolume = nil
            } label: {
              Text(verbatim: "Lua")
            }
            .disabled(setup.overrides.playbackVolume == nil)
            .controlSize(.small)
            Text(level.wrappedValue, format: .percent.precision(.fractionLength(0)))
              .monospacedDigit().frame(minWidth: 48, alignment: .trailing)
          }
          Slider(value: level, in: 0...1, step: 0.01)
            .accessibilityLabel(text("Volume when lowered"))
          Text(verbatim: text("Percentage of the volume before recording."))
            .font(.callout).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, 14)
      }
    }
  }

  private func label(_ mode: PlaybackMode) -> String {
    switch mode {
    case .off: text("Off")
    case .lower: text("Lower volume")
    case .pause: text("Pause")
    }
  }

  private func choice(_ mode: PlaybackMode?, symbol: String, title: String, help: String)
    -> some View
  {
    let selected = setup.overrides.playback == mode
    return Button {
      setup.overrides.playback = mode
      if mode == nil { setup.overrides.playbackVolume = nil }
    } label: {
      HStack(spacing: 12) {
        Image(systemName: symbol).frame(width: 24).foregroundStyle(.secondary)
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: title).fontWeight(.medium)
          Text(verbatim: help).font(.callout).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer()
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
          .foregroundStyle(selected ? Color.accentColor : Color.secondary)
      }.padding(.vertical, 10).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}
