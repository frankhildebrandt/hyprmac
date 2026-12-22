import HyprConfig
import SwiftUI

package struct VoicePreferences: View {
  let setup: VoiceSetup
  private var text: AppText { setup.text }
  private var current: VoiceProfile { setup.settings.profile(for: "") }
  @State private var language = ""
  @State private var showKey = false

  package init(_ setup: VoiceSetup) { self.setup = setup }

  package var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      banner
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
          "accessibility", text("Accessibility"), text("Recognize the shortcut and insert text."),
          setup.trusted ? nil : text("Allow"), action: setup.allowAccessibility)
      }
      .padding(.horizontal, 15).background(.primary.opacity(0.046), in: .rect(cornerRadius: 16))
      if setup.invalid {
        Text(verbatim: text("Check the Lua file, LuaJIT and shortcut conflicts."))
          .foregroundStyle(.orange).font(.callout)
      }
      speech
      HStack {
        Label("OpenAI", systemImage: "icloud").fontWeight(.semibold)
        Spacer()
        Button {
          showKey = true
        } label: {
          Text(verbatim: text("Manage key…"))
        }
      }.padding(.horizontal, 6)
      Text(verbatim: text("Cloud transcription is off unless you select OpenAI in Lua."))
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 6)
    }
    .padding(22).frame(width: 544)
    .task(id: setup.settings.speechLocales) {
      language = current.locale
      await setup.speechStatus()
    }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification))
    {
      _ in setup.refresh()
    }
    .sheet(isPresented: $showKey) { KeyPreferences(text: text) }
  }

  private var banner: some View {
    HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 5) {
        Text(verbatim: "HyprVoice").font(.system(size: 26, weight: .bold, design: .rounded))
        Text(verbatim: text("Hold, speak, release.")).foregroundStyle(.white.opacity(0.8))
      }
      Spacer()
      VoiceWave(level: 0.82, processing: false).frame(width: 190, height: 55)
    }
    .padding(20).foregroundStyle(.white)
    .background(
      LinearGradient(
        colors: [
          Color(red: 0.06, green: 0.14, blue: 0.19),
          Color(red: 0.14, green: 0.1, blue: 0.29),
        ], startPoint: .topLeading, endPoint: .bottomTrailing),
      in: .rect(cornerRadius: 18))
  }

  private var shortcut: String {
    if !setup.configured || setup.settings.rightOption { return text("Right Option (⌥)") }
    return setup.settings.holdKey ?? text("No shortcut configured")
  }

  private var speech: some View {
    let locale = language.isEmpty ? current.locale : language
    return VStack(alignment: .leading, spacing: 0) {
      HStack {
        Label(text("Default model"), systemImage: "waveform").fontWeight(.medium)
        Spacer()
        Text(verbatim: current.model.name(text) + " · " + current.locale)
      }.padding(.vertical, 12)
      Divider()
      HStack(spacing: 12) {
        Text(verbatim: text("On-device preview"))
        if setup.settings.speechLocales.count > 1 {
          Picker("", selection: $language) {
            ForEach(setup.settings.speechLocales, id: \.self) { Text(verbatim: $0) }
          }.labelsHidden().fixedSize()
        } else {
          Text(verbatim: locale).foregroundStyle(.secondary)
        }
        Spacer()
        if setup.prepared.contains(locale) {
          ready
        } else {
          Button {
            Task { await setup.prepare(locale) }
          } label: {
            Text(verbatim: setup.preparing == nil ? text("Prepare…") : text("Preparing…"))
          }
          .disabled(setup.preparing != nil)
        }
      }.padding(.vertical, 12)
      if setup.failed == locale {
        Text(verbatim: text("Apple speech recognition is unavailable for this language."))
          .foregroundStyle(.orange).font(.callout).padding(.bottom, 12)
      }
    }
    .padding(.horizontal, 15).background(.primary.opacity(0.046), in: .rect(cornerRadius: 16))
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
