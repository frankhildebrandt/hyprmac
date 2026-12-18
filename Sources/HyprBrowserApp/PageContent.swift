import SwiftUI
import WebKit

struct PageContent: View {
  let scene: BrowserScene

  var body: some View {
    Group {
      if let tab = scene.selected, !tab.isWeb {
        T3Content(scene: scene, tab: tab).id(tab.id)
      } else if let page = scene.page {
        if let message = page.failure {
          ContentUnavailableView {
            Label(scene.text("Page Unavailable"), systemImage: "network.slash")
          } description: {
            Text(scene.text(message)).textSelection(.enabled).frame(maxWidth: 430)
          } actions: {
            Button(scene.text("Try Again")) { scene.perform(.reload) }
          }
        } else {
          PageView(page: page).id(ObjectIdentifier(page))
        }
      } else {
        VStack(spacing: 16) {
          Image(systemName: "globe.europe.africa")
            .font(.system(size: 56, weight: .light))
            .foregroundStyle(.teal.gradient)
          Text(scene.window.name ?? "HyprBrowser").font(.title2.weight(.medium))
          Button {
            scene.perform(.showLocation, "current")
          } label: {
            Label(scene.text("Enter Address"), systemImage: "arrow.up.right")
          }
          .buttonStyle(.bordered)
          .controlSize(.large)
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(nsColor: .textBackgroundColor))
  }
}

private struct PageView: NSViewRepresentable {
  let page: WebKitPage

  func makeNSView(context: Context) -> WKWebView { page.view }
  func updateNSView(_ view: WKWebView, context: Context) {}
}
