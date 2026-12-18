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
      configError = ""
      if languageChanged {
        updateIcon()
        item.menu?.update()
      }
      if placementChanged { applyWorkspaceRules() } else { apply() }
    } catch {
      configError = error.localizedDescription
      throw error
    }
  }

  package func performCommand(_ args: [String]) {
    if args.first?.hasPrefix("browser.") == true {
      Task {
        do {
          try await BrowserBinding.send(args, session: Paths.test, launch: BrowserBinding.launch)
        } catch { failure = error.localizedDescription }
      }
      return
    }
    do { _ = try execute(args) } catch { failure = error.localizedDescription }
  }
}
