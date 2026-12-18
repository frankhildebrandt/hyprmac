import HyprConfig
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
      if let receipt = connection.receipt, receipt.state == .unconfirmed {
        VStack {
          Text(
            scene.text(
              "Request unconfirmed. Check the history or thread list before writing again.")
          )
          if receipt.lookup == .unsupported {
            Text(scene.text("The server cannot check whether a thread was started."))
          } else if receipt.operation == "launch" {
            if receipt.lookup == .pendingOrUnknown {
              Text(scene.text("The thread start is still unconfirmed."))
            }
            Button(scene.text("Check Thread Start with T3")) {
              scene.perform(.lookupT3, receipt.id.uuidString)
            }
          }
          Button(scene.text("Manually Verified – Allow Writing Again")) {
            scene.perform(.reviewedT3, receipt.id.uuidString)
          }
        }.padding(8)
      }
      if let history = state?.history {
        transcript(history)
        Divider()
        if connection.capabilities?.canSend == true && !history.thread.readOnly {
          composer
        } else {
          Label(scene.text("Read Only"), systemImage: "lock").foregroundStyle(.secondary).padding(
            10)
        }
      } else {
        ContentUnavailableView(
          scene.text("Load History"), systemImage: "text.bubble",
          description: Text(scene.text("Choose “Refresh” to read this thread.")))
      }
    }
    .disabled(connection.busy)
  }

  @ViewBuilder private var actions: some View {
    T3Projects(scene: scene, connection: connection)
    Spacer(minLength: 0)
    if let thread = state?.history?.thread {
      Text(verbatim: thread.statusLabel(scene.text)).font(.caption).foregroundStyle(.secondary)
    }
    Button(scene.text("Refresh"), systemImage: "arrow.clockwise") { scene.perform(.refreshT3) }
  }

  private func transcript(_ history: T3History) -> some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 18) {
        if history.earlierPosition != nil {
          Button(scene.text("Load Earlier Messages")) { scene.perform(.earlierT3) }
        }
        if history.messages.isEmpty {
          Text(scene.text("No messages yet")).foregroundStyle(.secondary)
        }
        ForEach(history.messages, id: \.position) { item in
          VStack(alignment: .leading, spacing: 5) {
            T3MessageLabel(scene: scene, message: item)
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
      case .pending: Text(scene.text("Sending…"))
      case .sent: Text(scene.text("Delivery confirmed. Refresh the history for new replies."))
      case .unknown:
        Text(scene.text("Delivery unconfirmed. Check the history before sending again."))
      case nil: EmptyView()
      }
      HStack(alignment: .bottom) {
        TextField(scene.text("Message This Thread"), text: $message, axis: .vertical)
          .lineLimit(1...6)
        Button(scene.text("Send"), systemImage: "paperplane") {
          submitted = message
          scene.perform(.sendT3, tab.uuidString, message)
        }
        .buttonStyle(.borderedProminent)
        .disabled(
          !connection.canSend(tab)
            || message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
    .padding(12)
    .onChange(of: state?.delivery) { _, delivery in
      if delivery == .sent && submitted == message { message = "" }
      if delivery != .pending { submitted = nil }
    }
  }
}

extension T3Thread {
  func statusLabel(_ text: AppText) -> String {
    switch status {
    case "idle": text("Ready")
    case "running": text("Running")
    case "waiting": text("Waiting")
    case "starting": text("Starting")
    case "preparing": text("Preparing")
    case "queued": text("Queued")
    case "completed": text("Completed")
    case "interrupted": text("Interrupted")
    case "failed": text("Failed")
    case "cancelled": text("Cancelled")
    case "rolled_back": text("Rolled Back")
    default: status
    }
  }
}
