import Foundation
import HyprConfig
import HyprIPC

extension Host: HotKeyReceiver {
  func reload() throws {
    do {
      let candidate = try Settings.read(Paths.config)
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
    guard ToolApp.other(for: args) == nil else { return perform([args]) }
    do { _ = try execute(args) } catch {
      diagnostics.commandFailed(args, message: error.localizedDescription)
    }
  }

  /// Run commands one after another. A failure keeps the remaining ones from acting on a wrong
  /// window.
  func perform(_ steps: [[String]]) {
    Task {
      for args in steps {
        do {
          if let app = ToolApp.other(for: args) {
            try await app.send(args)
          } else {
            _ = try execute(args)
          }
        } catch { return diagnostics.commandFailed(args, message: error.localizedDescription) }
      }
    }
  }
}
