import HyprConfig
import SwiftUI

struct ChatPreferences: View {
  @Bindable var setup: VoiceSetup
  @Bindable var plan: ChatPlan
  @State private var login: Task<Void, Never>?
  private var text: AppText { setup.text }
  private let usage = URL(string: "https://chatgpt.com/settings/usage")!

  var body: some View {
    VStack(alignment: .leading, spacing: 13) {
      HStack {
        Text(verbatim: text("Text correction")).font(.headline)
        Spacer()
        if plan.busy { ProgressView().controlSize(.small) }
        Link(destination: usage) { Text(verbatim: text("Manage usage")) }
      }
      Text(
        verbatim: text(
          "ChatGPT can correct spelling and punctuation using your plan or credits. Speech recognition is separate."
        )
      )
      .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      if let failure = plan.failure {
        Text(verbatim: failure.description(text)).font(.callout).foregroundStyle(.orange)
          .fixedSize(horizontal: false, vertical: true)
      }
      if !plan.accounts.isEmpty { accounts }
      if plan.active == nil { signInButton }
      if plan.active?.canUsePlan == true { preferences }
      if login != nil {
        Button {
          login?.cancel()
        } label: {
          Text(verbatim: text("Cancel"))
        }
      }
    }
    .task {
      plan.restore()
      if plan.models.isEmpty && plan.failure == nil { await plan.refreshCatalog() }
    }
    .onDisappear { login?.cancel() }
    .alert(text("You’re using your ChatGPT plan"), isPresented: $plan.welcome) {
      Button(text("Got it")) {}
    } message: {
      Text(
        verbatim: text(
          "Corrections use your ChatGPT plan or credits. Manage usage in ChatGPT settings."))
    }
  }

  private func signIn(_ account: ChatAccount?) {
    guard !plan.busy && login == nil else { return }
    login = Task {
      let session = plan.session
      await plan.signIn(existing: account)
      if session != plan.session { setup.overrides.chatModel = nil }
      login = nil
    }
  }

  private var signInButton: some View {
    Button {
      signIn(nil)
    } label: {
      HStack(spacing: 10) {
        if let url = setup.bundle.url(forResource: "chatgpt-logo-white", withExtension: "svg"),
          let logo = NSImage(contentsOf: url)
        {
          Image(nsImage: logo).resizable().frame(width: 21, height: 21)
        }
        Text(verbatim: text("Continue with ChatGPT")).fontWeight(.medium)
      }
      .padding(.horizontal, 20).frame(height: 42).foregroundStyle(.white)
      .background(.black, in: Capsule()).overlay(Capsule().stroke(.white.opacity(0.25)))
    }
    .buttonStyle(.plain).disabled(plan.busy)
  }

  private var accounts: some View {
    HStack {
      Menu {
        ForEach(plan.accounts) { item in
          Button {
            signIn(item)
          } label: {
            Text(verbatim: item.label)
          }
        }
        Divider()
        Button {
          signIn(nil)
        } label: {
          Text(verbatim: text("Add account"))
        }
      } label: {
        Text(verbatim: plan.active?.label ?? text("Choose account")).lineLimit(1)
      }.frame(maxWidth: 270)
      Spacer()
      if plan.active != nil {
        Button {
          Task {
            await plan.signOut()
            setup.overrides.chatModel = nil
          }
        } label: {
          Text(verbatim: text("Sign out"))
        }
      }
    }.disabled(plan.busy)
  }

  private var preferences: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Label(text("Using ChatGPT plan"), systemImage: "person.crop.circle")
        Spacer()
        if plan.models.isEmpty || plan.failure != nil {
          Button {
            Task { await plan.refreshCatalog() }
          } label: {
            Text(verbatim: text("Reload models"))
          }
        } else {
          Picker(text("Text model"), selection: $setup.overrides.chatModel) {
            ForEach(plan.models) { model in
              Text(verbatim: model.name).tag(model.id == plan.models.first?.id ? nil : model.id)
            }
          }.labelsHidden().frame(width: 205)
        }
      }
      Picker(text("Text correction"), selection: $setup.overrides.rewrite) {
        Text(verbatim: "Lua").tag(Bool?.none)
        Text(verbatim: text("Off")).tag(Optional(false))
        Text(verbatim: text("All apps")).tag(Optional(true))
      }.pickerStyle(.segmented).labelsHidden()
      Text(
        verbatim: setup.overrides.rewrite == true
          ? text(
            "ChatGPT receives the transcript for correction in every app. Audio stays with your selected speech provider."
          )
          : text(
            "Only enabled apps send their transcripts. Signing in alone keeps correction off by default."
          )
      )
      .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }.padding(14).background(.primary.opacity(0.046), in: .rect(cornerRadius: 16))
      .disabled(plan.busy)
  }
}

extension ChatFailure {
  func description(_ text: AppText) -> String {
    switch self {
    case .signIn: text("Sign in again to use ChatGPT.")
    case .permission: text("ChatGPT plan usage is unavailable. Check your account and permissions.")
    case .storage: text("HyprVoice couldn’t open or save your protected account data.")
    case .limit: text("Usage limit reached. Check your usage before reloading models.")
    case .unavailable: text("ChatGPT is unavailable. Dictation continues without correction.")
    case .unconfirmedRevocation:
      text("Signed out locally. Check the connection in ChatGPT settings.")
    }
  }
}
