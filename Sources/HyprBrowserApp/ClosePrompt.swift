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
        Label("Fenster und alle Tabs schließen?", systemImage: "exclamationmark.triangle")
          .font(.headline)
        if request.otherTabs > 0 {
          Text(
            request.otherTabs == 1
              ? "Ein Tab gehört zu einem anderen Profil."
              : "\(request.otherTabs) Tabs gehören zu anderen Profilen."
          )
        }
        if request.pins > 0 {
          Text(
            request.pins == 1
              ? "In diesem Fenster geht ein Pin verloren."
              : "In diesem Fenster gehen \(request.pins) Pins verloren."
          )
        }
        Text("Dieses Fenster hat keinen Namen. Beim Schließen gehen alle seine Tabs verloren.")
          .foregroundStyle(.secondary)
        HStack {
          Spacer()
          Button("Abbrechen") { scene.answerClose(discard: false) }
            .focused($cancelFocused)
          Button("Alle Tabs verwerfen", role: .destructive) { scene.answerClose(discard: true) }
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
