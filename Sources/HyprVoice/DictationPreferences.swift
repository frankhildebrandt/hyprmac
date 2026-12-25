import HyprConfig
import SwiftUI

struct DictationPreferences: View {
  @Bindable var setup: VoiceSetup
  private var text: AppText { setup.text }
  private var profile: VoiceProfile { setup.effective.profile(for: "") }
  private var locales: [String] {
    let common = [
      "de-DE", "en-US", "en-GB", "es-ES", "fr-FR", "it-IT", "nl-NL", "pt-BR", "pl-PL", "ja-JP",
    ]
    return Set(common + setup.speechChoices + setup.settings.speechLocales + [profile.locale])
      .sorted()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(
        verbatim: text(
          "Changes apply to your next dictation in every app. Your Lua file stays unchanged.")
      )
      .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      VStack(spacing: 0) {
        field(text("Speech model")) {
          Picker("", selection: $setup.overrides.model) {
            Text(verbatim: "Lua · " + setup.settings.profile(for: "").model.name(text)).tag(
              VoiceChoice?.none)
            ForEach(VoiceChoice.allCases, id: \.self) { choice in
              Text(verbatim: choice.name(text)).tag(Optional(choice))
                .disabled(choice.pack != nil && !setup.available.contains(choice))
            }
          }
        }
        Divider()
        field(text("Spoken language")) {
          Picker("", selection: $setup.overrides.locale) {
            Text(verbatim: "Lua · " + setup.settings.profile(for: "").locale).tag(String?.none)
            ForEach(locales, id: \.self) { code in
              Text(verbatim: Locale.current.localizedString(forIdentifier: code) ?? code).tag(
                Optional(code))
            }
          }
        }
        Divider()
        field(text("Final period")) {
          Picker("", selection: $setup.overrides.punctuation) {
            Text(verbatim: "Lua").tag(VoiceProfile.Punctuation?.none)
            Text(verbatim: text("Keep")).tag(Optional(VoiceProfile.Punctuation.keep))
            Text(verbatim: text("Add if missing")).tag(Optional(VoiceProfile.Punctuation.sentence))
            Text(verbatim: text("Remove")).tag(Optional(VoiceProfile.Punctuation.trim))
          }
        }
        Divider()
        field(text("Mode")) {
          Picker("", selection: $setup.overrides.mode) {
            Text(verbatim: "Lua · " + setup.settings.profile(for: "").startMode.title(text)).tag(
              String?.none)
            Text(verbatim: VoiceMode?.none.title(text)).tag(Optional(VoiceSettings.noMode))
            ForEach(profile.modes) { mode in
              Text(verbatim: Optional(mode).title(text)).tag(Optional(mode.id))
                .disabled(setup.rewriter(mode, profile) == nil)
            }
          }
        }
        Divider()
        field(text("Activation word")) {
          Picker("", selection: $setup.overrides.activation) {
            Text(verbatim: "Lua · " + (setup.settings.activation.map(quoted) ?? text("Off")))
              .tag(Bool?.none)
            Text(verbatim: quoted(setup.settings.activation ?? .standard)).tag(Optional(true))
            Text(verbatim: text("Off")).tag(Optional(false))
          }
        }
        Divider()
        field(text("App language")) {
          Picker("", selection: $setup.overrides.language) {
            Text(verbatim: "Lua · " + (setup.settings.language?.rawValue ?? "macOS")).tag(
              AppLanguage?.none)
            ForEach(AppLanguage.allCases, id: \.self) { language in
              let code = language.rawValue
              Text(
                verbatim: Locale(identifier: code).localizedString(forLanguageCode: code)?
                  .capitalized ?? code
              )
              .tag(Optional(language))
            }
          }
        }
      }
      .padding(.horizontal, 15).preferenceCard()
      if setup.effective.activation != nil {
        Text(
          verbatim: text(
            "HyprVoice keeps the microphone open and listens on this Mac. A pause ends the dictation."
          )
        )
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      if profile.modes.contains(where: { setup.rewriter($0, profile) == nil }) {
        Text(
          verbatim: text(
            "Unavailable modes need Apple Intelligence, a language installed for translation or a ChatGPT sign-in."
          )
        )
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      if let notice = setup.apiNotice(for: profile.model) {
        Label(notice, systemImage: "icloud")
          .foregroundStyle(.orange).font(.callout)
          .fixedSize(horizontal: false, vertical: true)
      } else {
        HStack {
          Text(
            verbatim: profile.model == .parakeet
              ? text("Parakeet detects the language. Apple uses your selection for the preview.")
              : text("Apple provides the live preview on this Mac.")
          )
          .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          Spacer()
          Button(text("Models")) { setup.page = .models }.fixedSize()
        }
      }
      Button {
        setup.contextSaveFailed = false
        setup.page = .fieldContext
      } label: {
        Label(text("Field context"), systemImage: "text.cursor")
      }
    }
  }

  private func quoted(_ phrase: ActivationPhrase) -> String { text("“%@”", phrase.text) }

  private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content)
    -> some View
  {
    HStack {
      Text(verbatim: label).fontWeight(.medium)
      Spacer()
      content().labelsHidden().accessibilityLabel(label).frame(width: 226)
    }.padding(.vertical, 13)
  }
}
