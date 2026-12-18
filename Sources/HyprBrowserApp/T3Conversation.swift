import HyprT3
import SwiftUI

struct T3Conversation: View {
  let scene: BrowserScene
  let connection: T3Connection
  let tab: UUID
  @State private var message = ""
  @State private var submitted: String?
  private var state: T3ViewState? { connection.views[tab] }

  var body: some View {
    VStack(spacing: 0) {
      ViewThatFits(in: .horizontal) {
        HStack { actions }
        VStack { actions }
      }
      .padding(10)
      Divider()
      if let history = state?.history {
        transcript(history)
        Divider()
        if connection.canSend(tab) {
          composer
        } else {
          Label("Nur lesen", systemImage: "lock").foregroundStyle(.secondary).padding(10)
        }
      } else {
        ContentUnavailableView(
          "Verlauf laden", systemImage: "text.bubble",
          description: Text("Wähle „Aktualisieren“, um diesen Thread zu lesen."))
      }
    }
    .disabled(connection.busy)
  }

  @ViewBuilder private var actions: some View {
    T3Projects(scene: scene, connection: connection)
    Spacer(minLength: 0)
    if let thread = state?.history?.thread {
      Text(verbatim: thread.status).font(.caption).foregroundStyle(.secondary)
    }
    Button("Aktualisieren", systemImage: "arrow.clockwise") { scene.perform(.refreshT3) }
  }

  private func transcript(_ history: T3History) -> some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 18) {
        if history.earlierPosition != nil {
          Button("Ältere Nachrichten laden") { scene.perform(.earlierT3) }
        }
        if history.messages.isEmpty { Text("Noch keine Nachrichten").foregroundStyle(.secondary) }
        ForEach(history.messages, id: \.position) { item in
          VStack(alignment: .leading, spacing: 5) {
            Group {
              switch item.role {
              case "assistant": Text("Assistent")
              case "user": Text("Eingabe")
              default: Text(verbatim: item.role)
              }
            }
            .font(.caption.bold()).foregroundStyle(
              item.role == "user" ? Color.accentColor : .secondary)
            Text(verbatim: item.text).textSelection(.enabled).fixedSize(
              horizontal: false, vertical: true)
          }
        }
      }
      .frame(maxWidth: 780, alignment: .leading)
      .padding()
    }
    .defaultScrollAnchor(.bottom, for: .initialOffset)
  }

  private var composer: some View {
    VStack(alignment: .leading) {
      switch state?.delivery {
      case .pending: Text("Wird gesendet …")
      case .sent: Text("Versand bestätigt. Aktualisiere den Verlauf für neue Antworten.")
      case .unknown: Text("Versand unbestätigt. Prüfe vor einem erneuten Senden den Verlauf.")
      case nil: EmptyView()
      }
      HStack(alignment: .bottom) {
        TextField("Nachricht an diesen Thread", text: $message, axis: .vertical)
          .lineLimit(1...6)
        Button("Senden", systemImage: "paperplane") {
          submitted = message
          scene.perform(.sendT3, tab.uuidString, message)
        }
        .buttonStyle(.borderedProminent)
        .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
    .padding(12)
    .onChange(of: state?.delivery) { _, delivery in
      if delivery == .sent && submitted == message { message = "" }
      if delivery != .pending { submitted = nil }
    }
  }
}
