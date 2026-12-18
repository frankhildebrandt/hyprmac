import HyprT3
import SwiftUI

extension T3Message {
  package enum BrowserAuthor {
    case agent, user, system, mcp, unknown
  }

  package var browserAuthor: BrowserAuthor {
    if creationSource == "mcp", senderThreadID == nil { return .mcp }
    return switch createdBy {
    case "agent": .agent
    case "user": .user
    case "system": .system
    default: .unknown
    }
  }
}

struct T3MessageLabel: View {
  let scene: BrowserScene
  let message: T3Message

  var body: some View {
    HStack {
      switch message.role {
      case "system": Text(scene.text("System"))
      case "agent": Text(scene.text("Agent"))
      case "assistant": Text(scene.text("Assistant"))
      case "user": Text(scene.text("Input"))
      default: Text(verbatim: message.role)
      }
      switch message.browserAuthor {
      case .agent: Text(scene.text("Agent"))
      case .system: Text(scene.text("System"))
      case .user: Text(scene.text("User"))
      case .mcp: Text(scene.text("Via MCP"))
      case .unknown: EmptyView()
      }
      if let sender = message.senderThreadID {
        Text(verbatim: sender).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
      }
    }
    .font(.caption.bold())
    .foregroundStyle(message.role == "user" ? Color.accentColor : .secondary)
  }
}
