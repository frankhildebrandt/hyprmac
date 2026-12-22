import HyprConfig
import SwiftUI

extension SpeechPack {
  var sizeLabel: String {
    ByteCountFormatter.string(fromByteCount: Int64(total), countStyle: .file)
  }
}

struct ModelPreferences: View {
  let setup: VoiceSetup
  @State private var language = ""
  private var text: AppText { setup.text }
  private var locales: [String] { setup.effective.speechLocales }
  private var locale: String { locales.contains(language) ? language : locales[0] }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      VStack(spacing: 0) {
        apple(.standard)
        Divider()
        apple(.dictation)
        ForEach(VoiceChoice.allCases, id: \.self) { choice in
          if let pack = choice.pack {
            Divider()
            model(choice, pack)
          }
        }
      }
      .padding(.horizontal, 15).background(.primary.opacity(0.046), in: .rect(cornerRadius: 16))
      if setup.failed == locale {
        hint(text("Apple speech recognition is unavailable for this language."), warning: true)
      } else if setup.downloadError != nil {
        hint(
          text("Download failed. Check your connection and free space, then try again."),
          warning: true)
      } else {
        hint(text("Whisper and Parakeet download from Hugging Face. Recognition runs on this Mac."))
      }
    }
  }

  private func hint(_ message: String, warning: Bool = false) -> some View {
    Text(verbatim: message).font(.callout).foregroundStyle(warning ? Color.orange : .secondary)
      .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 5)
  }

  private func apple(_ engine: AppleSpeech) -> some View {
    HStack {
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: engine.choice.name(text)).fontWeight(.semibold)
        Text(
          verbatim: engine == .dictation
            ? text("On-device with vocabulary hints") : text("On-device preview")
        ).font(.caption).foregroundStyle(.secondary)
      }
      Spacer()
      if locales.count > 1 {
        Picker("", selection: Binding(get: { locale }, set: { language = $0 })) {
          ForEach(locales, id: \.self) { Text(verbatim: $0).tag($0) }
        }.fixedSize().labelsHidden().accessibilityLabel(text("Spoken language"))
      } else {
        Text(verbatim: locale).foregroundStyle(.secondary)
      }
      if setup.prepared[engine]?.contains(locale) == true {
        use(engine.choice)
      } else {
        Button {
          let selected = locale
          Task { await setup.prepare(engine, language: selected) }
        } label: {
          Text(verbatim: setup.preparing != engine ? text("Prepare…") : text("Preparing…"))
        }
        .disabled(setup.preparing != nil)
      }
    }.frame(height: 60)
  }

  private func model(_ choice: VoiceChoice, _ pack: SpeechPack) -> some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 3) {
        Text(verbatim: choice.title).fontWeight(.semibold)
        if setup.downloading == choice {
          ProgressView(value: Double(setup.received), total: Double(pack.total))
            .progressViewStyle(.linear).accessibilityLabel(choice.title)
        } else {
          Text(verbatim: pack.sizeLabel).font(.caption).foregroundStyle(.secondary)
            .monospacedDigit()
        }
      }
      Spacer(minLength: 0)
      if setup.downloading == choice {
        Text(
          (Double(setup.received) / Double(pack.total)).formatted(
            .percent.precision(.fractionLength(0)))
        )
        .monospacedDigit().foregroundStyle(.secondary)
        Button(action: setup.cancelDownload) { Text(verbatim: text("Cancel")) }
      } else if setup.available.contains(choice) {
        use(choice)
      } else {
        Button {
          setup.download(choice)
        } label: {
          Label(text("Download"), systemImage: "arrow.down.circle")
        }.disabled(setup.downloading != nil)
      }
    }.frame(height: 57)
  }

  @ViewBuilder private func use(_ choice: VoiceChoice) -> some View {
    if setup.overrides.model == choice
      && (choice.engine.appleSpeech == nil || setup.overrides.locale == locale)
    {
      Label(text("In use"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        .fixedSize()
    } else {
      Label(text("Ready"), systemImage: "checkmark.circle.fill").foregroundStyle(.green).fixedSize()
      Button {
        if let engine = choice.engine.appleSpeech {
          setup.useApple(locale, engine: engine)
        } else {
          setup.overrides.model = choice
        }
      } label: {
        Text(verbatim: text("Use"))
      }
    }
  }
}
