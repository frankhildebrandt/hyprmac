import HyprAvatarControl
import SwiftUI

/// Notes, the next slide and turning pages. Without a talk it offers to open one.
struct TalkPanel: View {
  let console: Console
  let stage: StageActions

  var body: some View {
    ConsoleSection(title: stage.text("Presentation")) {
      if let deck = stage.state.deck {
        HStack(alignment: .firstTextBaseline) {
          slides
          Spacer()
          Text(verbatim: place(deck)).monospacedDigit().foregroundStyle(Color.holoSoft)
        }
        ProgressView(value: Double(deck.index + 1), total: Double(deck.slides.count))
        if let notes = deck.slide.notes ?? deck.slide.say { self.notes(notes) }
        if deck.index + 1 < stage.slides.count { upcoming(stage.slides[deck.index + 1]) }
        controls
        ActionGrid(actions: [stage.endTalk], perform: console.perform)
      } else {
        ActionGrid(
          actions: [stage.openTalk, stage.showSlide, stage.closeDisplay], perform: console.perform)
      }
    }
  }

  private func place(_ deck: Deck) -> String {
    let step = deck.part.map { " · \($0.step)/\($0.of)" } ?? ""
    return "\(deck.index + 1) / \(deck.slides.count)" + step
  }

  /// The current slide. Its menu jumps to any other one.
  private var slides: some View {
    Menu {
      ForEach(stage.slides) { slide in
        Button {
          console.perform(slide)
        } label: {
          Text(verbatim: slide.title)
        }
      }
    } label: {
      Text(verbatim: stage.slides.first(where: \.isOn)?.title ?? "").font(.title3.bold())
    }
    .menuStyle(.button).buttonStyle(.plain).fixedSize(horizontal: false, vertical: true)
  }

  private func notes(_ text: String) -> some View {
    Text(verbatim: text).font(.title3).textSelection(.enabled)
      .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
  }

  private func upcoming(_ slide: StageAction) -> some View {
    Text(verbatim: stage.text("Next: %@", slide.title))
      .font(.callout).foregroundStyle(Color.holoSoft).lineLimit(2)
  }

  private var controls: some View {
    HStack(spacing: 6) {
      button(stage.previous, "backward.fill")
      button(stage.playback, stage.state.deck?.isPlaying == true ? "pause.fill" : "play.fill")
      button(stage.next, "forward.fill")
    }
  }

  private func button(_ action: StageAction, _ symbol: String) -> some View {
    ConsoleButton(action: action, perform: console.perform) {
      Image(systemName: symbol).font(.title2).frame(height: 44)
    }
  }
}
