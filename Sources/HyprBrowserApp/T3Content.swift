import HyprBrowserKit
import HyprT3
import SwiftUI

struct T3Content: View {
  let scene: BrowserScene
  let tab: BrowserTab
  @State private var endpoint = ""

  private var connection: T3Connection? { scene.connections?.profiles[scene.window.workspace] }

  var body: some View {
    if case .t3(let target) = tab.content {
      VStack(spacing: 0) {
        header(target)
        Divider()
        if let failure = connection?.failure,
          failure != .disconnected || connection?.canResume != true
        {
          Label(failure.notice, systemImage: "exclamationmark.triangle")
            .foregroundStyle(.orange).padding(8)
        }
        if let connection, connection.capabilities != nil {
          if let original = tab.endpoint, original != connection.endpoint {
            ContentUnavailableView {
              Label("Anderer T3-Server", systemImage: "lock")
            } description: {
              Text("Trenne die Verbindung und verbinde dich mit \(original.absoluteString).")
            }
          } else {
            T3Conversation(scene: scene, connection: connection, tab: tab.id)
              .id(ObjectIdentifier(connection))
          }
        } else if let connection, connection.canResume {
          ContentUnavailableView {
            Label("T3-Sitzung unterbrochen", systemImage: "network.slash")
          } description: {
            Text("Deine Freigabe ist noch gültig. Offene Aufträge bleiben erhalten.")
          } actions: {
            Button("Erneut verbinden") {
              scene.perform(.connectT3, connection.endpoint.absoluteString)
            }
            .disabled(connection.busy)
          }
        } else {
          login
        }
      }
    } else {
      ContentUnavailableView {
        Label("Geschützter T3-Pin", systemImage: "lock")
      } description: {
        Text("Dieser Thread gehört zum Profil „\(scene.origin(of: tab) ?? "")“.")
      } actions: {
        Button("Zum Profil wechseln") { scene.perform(.originT3) }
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
      if connection?.busy == true { ProgressView().controlSize(.small) }
      if connection != nil {
        Button("Trennen") { scene.perform(.disconnectT3) }
      }
    }
    .padding(12)
  }

  private var login: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        Text("Mit T3 Code verbinden").font(.title2.bold())
        Text(
          "Nur einen vertrauten MCP-Endpunkt eingeben. Die Freigabe im Systembrowser gilt für dieses Profil."
        ).foregroundStyle(.secondary)
        if connection == nil {
          TextField("https://server.example/mcp", text: $endpoint)
            .textContentType(.URL)
            .accessibilityLabel("MCP-Endpunkt")
        } else {
          Text("Um den Server zu wechseln, trenne zuerst die Verbindung.")
        }
        Button("Anmeldung öffnen") {
          scene.perform(.connectT3, connection?.endpoint.absoluteString ?? endpoint)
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
  fileprivate var notice: LocalizedStringKey {
    switch self {
    case .unconfirmed: "T3 hat den Auftrag noch nicht bestätigt."
    case .invalidEndpoint: "Prüfe die Adresse des MCP-Endpunkts."
    case .authorizationFailed, .disconnected:
      "Die Verbindung ist nicht autorisiert. Melde dich erneut an."
    case .forbidden: "Für diese Aktion fehlt die Freigabe."
    case .invalidResponse: "Die Antwort des Servers ist ungültig."
    case .invalidInput: "Prüfe die Eingabe."
    case .requestFailed, .unavailable:
      "T3 ist nicht erreichbar oder konnte die Anfrage nicht abschließen."
    }
  }
}
