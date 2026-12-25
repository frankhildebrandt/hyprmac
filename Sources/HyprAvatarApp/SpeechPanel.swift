import HyprAvatarControl
import SwiftUI

/// Words that the figure says at once.
struct SpeechPanel: View {
  let console: Console
  let stage: StageActions
  @State private var words = ""

  private var isBlank: Bool { words.allSatisfy(\.isWhitespace) }

  var body: some View {
    ConsoleSection(title: stage.text("Speech")) {
      TextField(stage.text("What should the figure say?"), text: $words, axis: .vertical)
        .textFieldStyle(.plain).font(.body).lineLimit(2...6).onSubmit(speak)
        .padding(9).background(.black.opacity(0.35), in: .rect(cornerRadius: 7))
      HStack(spacing: 6) {
        Button(action: speak) {
          Label(stage.text("Speak"), systemImage: "text.bubble.fill").lineLimit(1)
        }
        .buttonStyle(ConsoleButtonStyle(isOn: !isBlank)).disabled(isBlank)
        button(stage.silence, "stop.fill")
      }
      button(stage.microphone, stage.microphone.isOn ? "mic.fill" : "mic.slash")
      button(stage.mirror, "face.smiling")
    }
  }

  /// The words stay, so that they can be said again or corrected.
  private func speak() {
    if !isBlank { console.send([AvatarCommand.say.rawValue, words]) }
  }

  private func button(_ action: StageAction, _ symbol: String) -> some View {
    ConsoleButton(action: action, perform: console.perform) {
      Label(action.title, systemImage: symbol)
    }
  }
}
