import Foundation
import HyprConfig

extension Host: HotKeyReceiver {
  func reload() throws {
    do {
      var candidate = Settings()
      try candidate.reload(Paths.config)
      if testPID == nil && enabled { try keys.replace(candidate.bindings) }
      let placementChanged = candidate.workspaceRules != settings.workspaceRules
      let languageChanged = candidate.language != settings.language
      settings = candidate
      history.record("config.loaded")
      diagnostics.configError = ""
      if languageChanged {
        updateIcon()
        item.menu?.update()
      }
      if placementChanged { applyWorkspaceRules() } else { apply() }
    } catch {
      diagnostics.configError = error.localizedDescription
      throw error
    }
  }

  package func performCommand(_ args: [String]) {
    if args.first?.hasPrefix("terminal.") == true || args.first?.hasPrefix("voice.") == true {
      Task {
        do {
          try await Task.detached { _ = try Client.call(args) }.value
        } catch { diagnostics.failure = error.localizedDescription }
      }
      return
    }
    let apps = ["browser": "HyprBrowser", "avatar": "HyprAvatar"]
    if let app = args.first?.split(separator: ".").first.flatMap({ apps[String($0)] }) {
      Task {
        do {
          try await AppBinding.send(args, session: Paths.test) { try await AppBinding.launch(app) }
        } catch { diagnostics.failure = error.localizedDescription }
      }
      return
    }
    do { _ = try execute(args) } catch {
      diagnostics.commandFailed(args, message: error.localizedDescription)
    }
  }
}
