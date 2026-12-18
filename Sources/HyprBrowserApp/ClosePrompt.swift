import HyprBrowserKit
import SwiftUI

struct ClosePrompt: View {
  let scene: BrowserScene
  let request: CloseRequest
  @FocusState private var cancelFocused: Bool

  var body: some View {
    ZStack {
      Color.black.opacity(0.25).onTapGesture { scene.answerClose(discard: false) }
      VStack(alignment: .leading, spacing: 14) {
        Label(scene.text("Close the window and all tabs?"), systemImage: "exclamationmark.triangle")
          .font(.headline)
        if request.otherTabs == 1 {
          Text(scene.text("One tab belongs to another profile."))
        } else if request.otherTabs > 1 {
          Text(scene.text("%@ tabs belong to other profiles.", String(request.otherTabs)))
        }
        if request.pins == 1 {
          Text(scene.text("One pinned tab will be lost."))
        } else if request.pins > 1 {
          Text(scene.text("%@ pinned tabs will be lost.", String(request.pins)))
        }
        Text(scene.text("This window has no name. Closing it will discard all its tabs."))
          .foregroundStyle(.secondary)
        HStack {
          Spacer()
          Button(scene.text("Cancel")) { scene.answerClose(discard: false) }
            .focused($cancelFocused)
          Button(scene.text("Discard All Tabs"), role: .destructive) {
            scene.answerClose(discard: true)
          }
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      .padding(22)
      .frame(maxWidth: 390)
      .background(.regularMaterial, in: .rect(cornerRadius: 18))
      .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
      .onAppear { cancelFocused = true }
      .onExitCommand { scene.answerClose(discard: false) }
    }
  }
}
