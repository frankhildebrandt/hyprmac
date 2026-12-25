import HyprConfig
import SwiftUI

package enum VoicePage: String, CaseIterable {
  case general, dictation, dictionary, audio, models, chatgpt, fieldContext

  var tab: Self { self == .fieldContext ? .dictation : self }

  func title(_ text: AppText) -> String {
    switch self {
    case .general: text("General")
    case .dictation: text("Dictation")
    case .fieldContext: text("Field context")
    case .dictionary: text("Dictionary")
    case .audio: text("Audio")
    case .models: text("Models")
    case .chatgpt: "ChatGPT"
    }
  }
}

package struct VoicePreferences: View {
  @Bindable private var setup: VoiceSetup
  private var text: AppText { setup.text }

  package init(_ setup: VoiceSetup) { self.setup = setup }

  package var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      banner
      tabs
      Group {
        switch setup.page {
        case .general: GeneralPreferences(setup: setup)
        case .dictation: DictationPreferences(setup: setup)
        case .fieldContext: ContextPreferences(setup: setup) { setup.page = .dictation }
        case .dictionary: DictionaryPreferences(setup: setup)
        case .audio: AudioPreferences(setup: setup)
        case .models: ModelPreferences(setup: setup)
        case .chatgpt: ChatPreferences(setup: setup, plan: setup.chat)
        }
      }.frame(maxWidth: .infinity, alignment: .leading)
      Spacer(minLength: 0)
      Divider()
      HStack {
        if setup.page == .dictionary || setup.page == .fieldContext {
          Label(
            text("Personal entries are saved, even when you return to Lua."),
            systemImage: setup.page == .dictionary ? "book.closed" : "text.cursor"
          ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        } else {
          Image(systemName: setup.overrides.active ? "clock" : "doc.text")
            .foregroundStyle(setup.overrides.active ? Color.orange : .secondary)
          Text(
            verbatim: setup.overrides.active
              ? text("Until HyprVoice quits") : text("Using Lua settings")
          )
          .font(.callout).foregroundStyle(.secondary)
        }
        Spacer()
        Button(text("Back to Lua"), action: setup.resetOverrides)
          .disabled(!setup.overrides.active)
      }
    }
    .padding(22).frame(width: 544, height: 640)
    .task(id: setup.effective.speechLocales) { await setup.speechStatus() }
    .task { await setup.refreshModels() }
    .task { await setup.translator.refresh(setup.effective) }
    .sheet(item: $setup.wordEditor) { WordEditor(setup: setup, draft: $0) }
    .sheet(item: $setup.proposal) { request in
      PreferenceConfirmation(setup: setup, request: request)
    }
  }

  private var tabs: some View {
    HStack(spacing: 4) {
      ForEach(VoicePage.allCases.filter { $0 == $0.tab }, id: \.self) { page in
        let current = setup.page.tab == page
        Button {
          setup.page = page
        } label: {
          Text(verbatim: page.title(text))
            .font(.callout).lineLimit(1).minimumScaleFactor(0.82)
            .fontWeight(current ? .semibold : .regular)
            .foregroundStyle(current ? Color.primary : .secondary)
            .frame(maxWidth: .infinity).padding(.vertical, 7)
            .background(.primary.opacity(current ? 0.12 : 0), in: .rect(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(current ? .isSelected : [])
      }
    }
    .padding(3).background(.primary.opacity(0.04), in: .rect(cornerRadius: 10))
  }
  private var banner: some View {
    HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 5) {
        Text(verbatim: "HyprVoice").font(.system(size: 26, weight: .bold, design: .rounded))
        Text(verbatim: text("Hold, speak, release.")).foregroundStyle(.white.opacity(0.8))
      }
      Spacer()
      VoiceWave(level: 0.82).frame(width: 190, height: 55)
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

}

extension View {
  /// The background of one group of settings.
  func preferenceCard(radius: CGFloat = 16) -> some View {
    background(.primary.opacity(0.046), in: .rect(cornerRadius: radius))
  }
}
