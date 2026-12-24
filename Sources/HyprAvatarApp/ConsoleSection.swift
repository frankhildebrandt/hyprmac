import SwiftUI

/// A titled glass card of the console.
struct ConsoleSection<Content: View>: View {
  let title: String
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      Text(verbatim: title).font(.caption.bold()).textCase(.uppercase).tracking(1)
        .foregroundStyle(Color.holoLine)
      content
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(13)
    .background(.holoGlass, in: .rect(cornerRadius: 10))
    .overlay {
      RoundedRectangle(cornerRadius: 10).strokeBorder(Color.holoLine.opacity(0.6), lineWidth: 1)
        .shadow(color: .holoLine.opacity(0.7), radius: 4)
        .allowsHitTesting(false)
    }
  }
}

/// Buttons of equal width. What is on the stage lights up.
struct ActionGrid: View {
  let actions: [StageAction]
  let perform: (StageAction) -> Void

  var body: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 6)], spacing: 6) {
      ForEach(actions) { action in
        ConsoleButton(action: action, perform: perform) {
          Text(verbatim: action.title).minimumScaleFactor(0.75)
        }
      }
    }
  }
}

/// A button for one action. It lights up while the stage shows it.
struct ConsoleButton<Label: View>: View {
  let action: StageAction
  let perform: (StageAction) -> Void
  @ViewBuilder let label: Label

  var body: some View {
    Button {
      perform(action)
    } label: {
      label.lineLimit(1)
    }
    .buttonStyle(ConsoleButtonStyle(isOn: action.isOn)).disabled(!action.isEnabled)
    .help(action.title).accessibilityLabel(action.title)
    .accessibilityAddTraits(action.isOn ? .isSelected : [])
  }
}

struct ConsoleButtonStyle: ButtonStyle {
  var isOn = false
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    let shape = RoundedRectangle(cornerRadius: 7)
    configuration.label
      .font(.callout.weight(isOn ? .semibold : .regular))
      .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 32)
      .foregroundStyle(isOn ? Color.holoDark : .holoInk)
      .background(Color.holoLine.opacity(isOn ? 1 : configuration.isPressed ? 0.4 : 0.1), in: shape)
      .overlay { shape.strokeBorder(Color.holoLine.opacity(0.35), lineWidth: 1) }
      .shadow(color: .holoLine.opacity(isOn ? 0.55 : 0), radius: 5)
      .opacity(isEnabled ? 1 : 0.4)
      .contentShape(.rect)
  }
}
