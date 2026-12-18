import HyprBrowserKit
import SwiftUI

struct LocalSearchLogin: View {
  let scene: BrowserScene
  let entry: LocationEntry

  var body: some View {
    ScrollView {
      VStack(spacing: 12) {
        if scene.selected?.content == .protectedT3 {
          Text(scene.text("Protected T3 Pin"))
        } else if entry.checkingDesktop || scene.searchConnection?.busy == true {
          ProgressView(scene.text("Loading"))
        } else if let desktop = entry.desktop {
          Text(desktop.endpoint.absoluteString).font(.body.monospaced())
          if scene.activeConnection != nil && scene.searchConnection == nil {
            Text(scene.text("Disconnect before changing servers."))
          } else {
            Text(
              scene.text("Allow local thread search for this profile. Website sign-in is separate.")
            )
            .foregroundStyle(.secondary)
            let connection = scene.searchConnection
            if let failure = connection?.failure, connection?.canResume != true {
              Text(failure.notice(scene.text))
            }
            Button(
              connection?.canResume == true
                ? scene.text("Reconnect") : scene.text("Open Sign-In Page")
            ) {
              Task { await scene.connectForSearch(from: entry.id) }
            }
            .buttonStyle(.borderedProminent)
          }
        } else {
          Text(scene.text("Start T3 Code on this Mac and try again."))
        }
      }
      .multilineTextAlignment(.center)
      .padding(20)
      .frame(maxWidth: .infinity)
    }
    .scrollBounceBehavior(.basedOnSize)
    .defaultScrollAnchor(.center, for: .alignment)
  }
}
