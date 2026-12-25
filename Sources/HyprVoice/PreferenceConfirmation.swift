import HyprConfig
import HyprIPC
import SwiftUI

struct PreferenceConfirmation: View {
  let setup: VoiceSetup
  let request: VoiceProposal
  @State private var shareWord = false
  @State private var shareContext = false
  @State private var failed = false
  private var text: AppText { setup.text }
  private var description: String {
    switch request {
    case .reset: text("Back to Lua")
    case .resetUsage: text("Reset word counts")
    case .context(let change):
      text("Field context") + " · " + change.bundle + " · " + (change.mode?.title(text) ?? "Lua")
    case .cancelDownload(let model): text("Cancel") + " · " + model.title
    case .setting: text("Until HyprVoice quits") + " · " + request.id
    case .word(let change, let original, _):
      if change.favoriteOnly {
        text("Favorite for Groq")
      } else {
        change.remove ? text("Remove word") : original == nil ? text("Add word") : text("Edit word")
      }
    case .download(let choice, let locale):
      text("Download") + " · " + choice.name(text) + " · " + (choice.pack?.sizeLabel ?? locale)
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      Text(verbatim: text("Confirmation required")).font(.title2.bold())
      Text(verbatim: text("An external command requested this change in HyprVoice."))
      Text(verbatim: description).fontWeight(.medium)
      details
      HStack {
        Spacer()
        Button(text("Cancel")) { setup.proposal = nil }
        Button(text("Allow")) {
          guard setup.proposal?.id == request.id else { return }
          failed = !setup.acceptChange(shareWord: shareWord, shareContext: shareContext)
        }
        .buttonStyle(.borderedProminent)
        .disabled(
          !request.canAccept(
            shareWord: shareWord, shareContext: shareContext, settings: setup.settings))
      }
    }.padding(24).frame(width: 420)
  }

  @ViewBuilder private var details: some View {
    switch request {
    case .resetUsage:
      Text(
        verbatim: text("Clear Groq word counts for all apps? Favorites and sharing stay unchanged.")
      )
      if failed { Text(verbatim: text("Couldn’t reset word counts.")).foregroundStyle(.red) }
    case .word(let change, let original, _): word(change, replacing: original)
    case .context(let change):
      ContextNotice(setup: setup, mode: change.mode, bundle: change.bundle)
      if change.effective(in: setup.settings) == .cloud {
        Toggle(text("Allow cloud for this app"), isOn: $shareContext)
      }
    case .setting("model", let value):
      if let model = VoiceChoice(rawValue: value)?.engine, let notice = setup.apiNotice(for: model)
      {
        Text(verbatim: notice).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
      }
    case .setting("rewrite", "chatgpt"): chatNotice
    case .setting("mode", let id)
    where setup.settings.modes.first { $0.id == id }?.engine == .chatgpt:
      chatNotice
    case .setting, .reset, .cancelDownload, .download: EmptyView()
    }
  }

  private var chatNotice: some View {
    Text(
      verbatim: text(
        "ChatGPT receives the transcript for correction in every app. Audio stays with your selected speech provider."
      )
    ).foregroundStyle(.orange)
  }

  @ViewBuilder private func word(_ change: VoiceWordCommand, replacing original: VoiceWord?)
    -> some View
  {
    ScrollView {
      VStack(alignment: .leading, spacing: 8) {
        if let original {
          WordDetails(word: original, text: text)
          if !change.remove { Image(systemName: "arrow.down") }
        }
        if !change.remove || original == nil { WordDetails(word: change.word, text: text) }
      }
    }
    .frame(height: original != nil && !change.remove ? 176 : 100)
    if change.needsExistingEntry && original == nil {
      Text(verbatim: text("No matching personal entry.")).foregroundStyle(.orange)
    } else if original != nil {
      Text(verbatim: text("Changing this entry can restore earlier sharing rules."))
        .font(.callout).foregroundStyle(.secondary)
    }
    if change.needsSharingConsent { WordSharing(text: text, enabled: $shareWord) }
    if failed || setup.dictionary.invalid {
      Text(verbatim: text("Couldn’t save. Check the file and conflicting entries."))
        .foregroundStyle(.red)
    }
  }
}
