import HyprT3
import SwiftUI

extension T3Message {
  package enum BrowserAuthor: String {
    case agent, user, system, unknown
  }

  package var browserAuthor: BrowserAuthor {
    BrowserAuthor(rawValue: createdBy ?? "") ?? .unknown
  }
}

struct T3MessageLabel: View {
  let message: T3Message

  var body: some View {
    HStack {
      switch message.role {
      case "assistant": Text("Assistent")
      case "user": Text("Eingabe")
      default: Text(verbatim: message.role)
      }
      switch message.browserAuthor {
      case .agent: Text("Agent")
      case .system: Text("System")
      case .user: Text("Benutzer")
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
