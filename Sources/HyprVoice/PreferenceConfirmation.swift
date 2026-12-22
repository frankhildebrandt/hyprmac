import HyprConfig
import SwiftUI

struct PreferenceConfirmation: View {
  let setup: VoiceSetup
  let request: VoiceProposal
  private var text: AppText { setup.text }
  private var description: String {
    switch request {
    case .reset: text("Back to Lua")
    case .cancelDownload(let model): text("Cancel") + " · " + model.title
    case .setting: text("Until HyprVoice quits") + " · " + request.id
    case .download(let choice, _):
      text("Download") + " · " + request.id + (choice.pack.map { " · " + $0.sizeLabel } ?? "")
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      Text(verbatim: text("Confirmation required")).font(.title2.bold())
      Text(verbatim: text("A client requested this change in HyprVoice."))
      Text(verbatim: description).fontWeight(.medium)
      if case .setting("model", let value) = request,
        let notice = VoiceChoice(rawValue: value)?.engine.apiNotice(text)
      {
        Text(verbatim: notice).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
      }
      if case .setting("rewrite", "chatgpt") = request {
        Text(
          verbatim: text(
            "ChatGPT receives the transcript for correction in every app. Audio stays with your selected speech provider."
          )
        ).foregroundStyle(.orange)
      }
      HStack {
        Spacer()
        Button {
          setup.proposal = nil
        } label: {
          Text(verbatim: text("Cancel"))
        }
        Button {
          setup.acceptChange()
        } label: {
          Text(verbatim: text("Allow"))
        }
        .buttonStyle(.borderedProminent)
      }
    }.padding(24).frame(width: 420)
  }
}
