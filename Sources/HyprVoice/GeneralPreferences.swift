import HyprConfig
import SwiftUI

struct GeneralPreferences: View {
  let setup: VoiceSetup
  @State private var keyFor: VoiceKey?
  private var text: AppText { setup.text }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(spacing: 0) {
        row(
          "keyboard", text("Hold to dictate"), shortcut,
          setup.configured
            ? text("Show Lua file") : text("Use template"), action: setup.configure)
        Divider()
        row(
          "mic", text("Microphone"), text("Record while you dictate."),
          setup.microphone ? nil : text("Allow")
        ) {
          Task { await setup.allowMicrophone() }
        }
        Divider()
        row(
          "accessibility", text("Accessibility"),
          setup.viaHyprMac
            ? text("Shortcut and insertion via HyprMac.")
            : text("Recognize the shortcut and insert text."),
          setup.hasAccess ? nil : text("Allow"), action: setup.allowAccessibility)
        Divider()
        row("waveform", text("Default model"), modelDescription, text("Dictation")) {
          setup.page = .dictation
        }
      }
      .padding(.horizontal, 15).background(.primary.opacity(0.046), in: .rect(cornerRadius: 16))
      if let notice = setup.installNotice {
        Text(verbatim: notice).foregroundStyle(.orange).font(.callout)
          .fixedSize(horizontal: false, vertical: true)
      }
      if setup.invalid {
        Text(verbatim: text("Check the Lua file, LuaJIT and shortcut conflicts."))
          .foregroundStyle(.orange).font(.callout)
      }
      HStack {
        Label(text("Manage key…"), systemImage: "key").fontWeight(.semibold)
        Spacer()
        Button("OpenAI…") { keyFor = .openai }
        Button("Groq…") { keyFor = .groq }
      }.padding(.horizontal, 6)
      Text(
        verbatim: setup.apiNotice(for: setup.effective.profile(for: "").model)
          ?? text("Saving a key does not enable cloud transcription. Select a model in Dictation.")
      )
      .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      .padding(.horizontal, 6)
    }
    .sheet(item: $keyFor) { KeyPreferences(text: text, provider: $0) }
  }

  private var shortcut: String {
    if !setup.configured || setup.settings.rightOption { return text("Right Option (⌥)") }
    return setup.settings.holdKey ?? text("No shortcut configured")
  }

  private var modelDescription: String {
    let active = setup.effective
    let profile = active.profile(for: "")
    let model =
      profile.model == .whisper && active.local.whisperModel == nil
      ? active.local.whisperSize.title : profile.model.name(text)
    return (setup.overrides.model?.name(text) ?? model) + " · " + profile.locale
  }

  private var ready: some View {
    Label(text("Ready"), systemImage: "checkmark.circle.fill").foregroundStyle(.green).fixedSize()
  }

  private func row(
    _ icon: String, _ title: String, _ detail: String, _ button: String?,
    action: @escaping () -> Void
  ) -> some View {
    HStack(spacing: 12) {
      Image(systemName: icon).foregroundStyle(.secondary).font(.title3).frame(width: 24)
      VStack(alignment: .leading, spacing: 3) {
        Text(verbatim: title).fontWeight(.medium)
        Text(verbatim: detail).foregroundStyle(.secondary).font(.callout)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer()
      if let button {
        Button(action: action) { Text(verbatim: button) }.fixedSize()
      } else {
        ready
      }
    }.padding(.vertical, 13)
  }
}
