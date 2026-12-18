import HyprBrowserKit
import HyprConfig
import HyprT3
import SwiftUI

struct T3Content: View {
  let scene: BrowserScene
  let tab: BrowserTab

  private var connection: T3Connection? { scene.connections?.profiles[scene.window.workspace] }

  var body: some View {
    if case .t3(let target) = tab.content {
      VStack(spacing: 0) {
        header(target)
        Divider()
        if let failure = connection?.failure,
          failure != .disconnected || connection?.canResume != true
        {
          Label(failure.notice(scene.text), systemImage: "exclamationmark.triangle")
            .foregroundStyle(.orange).padding(8)
        }
        if let connection, connection.capabilities != nil {
          if let original = tab.endpoint, original != connection.endpoint {
            ContentUnavailableView {
              Label(scene.text("Different T3 Server"), systemImage: "lock")
            } description: {
              Text(scene.text("Disconnect, then connect to %@.", original.absoluteString))
            }
          } else {
            T3Conversation(scene: scene, connection: connection, tab: tab.id)
              .id(ObjectIdentifier(connection))
          }
        } else if let connection, connection.canResume {
          ContentUnavailableView {
            Label(scene.text("T3 Session Interrupted"), systemImage: "network.slash")
          } description: {
            Text(scene.text("Your authorization is still valid. Pending requests are preserved."))
          } actions: {
            Button(scene.text("Reconnect")) {
              scene.perform(.connectT3, connection.endpoint.absoluteString)
            }
            .disabled(connection.busy)
          }
        } else {
          T3Login(scene: scene, connection: connection) { scene.perform(.connectT3, $0) }
        }
      }
    } else {
      ContentUnavailableView {
        Label(scene.text("Protected T3 Pin"), systemImage: "lock")
      } description: {
        Text(scene.text("This thread belongs to the “%@” profile.", scene.origin(of: tab) ?? ""))
      } actions: {
        Button(scene.text("Switch to Profile")) { scene.perform(.originT3) }
      }
    }
  }

  private func header(_ target: T3ThreadID) -> some View {
    HStack(spacing: 10) {
      Image(systemName: "bubble.left.and.text.bubble.right").foregroundStyle(.tint)
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: connection?.views[tab.id]?.history?.thread.title ?? "T3 Code")
          .font(.headline)
        HStack(spacing: 6) {
          if let environment = target.environmentID { Text(verbatim: environment) }
          Text(verbatim: target.threadID).textSelection(.enabled)
          if let connection { Text(verbatim: connection.endpoint.absoluteString) }
        }
        .font(.caption).foregroundStyle(.secondary)
      }
      .lineLimit(1).truncationMode(.middle)
      Spacer(minLength: 0)
      if connection?.busy == true {
        ProgressView().controlSize(.small).accessibilityLabel(scene.text("Loading"))
      }
      if connection != nil {
        Button(scene.text("Disconnect")) { scene.perform(.disconnectT3) }
      }
    }
    .padding(12)
  }
}

struct T3Login: View {
  let scene: BrowserScene
  let connection: T3Connection?
  let connect: (String) -> Void
  @State private var endpoint = ""

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        Text(scene.text("Connect to T3 Code")).font(.title2.bold())
        Text(
          scene.text(
            "Enter only a trusted MCP endpoint. Authorization in the system browser applies to this profile."
          )
        ).foregroundStyle(.secondary)
        if connection == nil {
          TextField("https://server.example/mcp", text: $endpoint)
            .textContentType(.URL)
            .accessibilityLabel(scene.text("MCP Endpoint"))
        } else {
          Text(scene.text("Disconnect before changing servers."))
        }
        Button(
          connection?.canResume == true ? scene.text("Reconnect") : scene.text("Open Sign-In Page")
        ) {
          connect(connection?.endpoint.absoluteString ?? endpoint)
        }
        .buttonStyle(.borderedProminent)
        .disabled(connection?.busy == true || (connection == nil && endpoint.isEmpty))
      }
      .frame(maxWidth: 420)
      .padding(24)
    }
    .defaultScrollAnchor(.center, for: .alignment)
  }
}

extension T3Error {
  func notice(_ text: AppText) -> String {
    switch self {
    case .unconfirmed: text("T3 has not yet confirmed the request.")
    case .invalidEndpoint: text("Check the MCP endpoint address.")
    case .authorizationFailed, .disconnected:
      text("This connection is not authorized. Sign in again.")
    case .forbidden: text("You do not have permission for this action.")
    case .invalidResponse: text("The server returned an invalid response.")
    case .invalidInput: text("Check your input.")
    case .requestFailed, .unavailable:
      text("T3 is unavailable or could not complete the request.")
    }
  }
}
