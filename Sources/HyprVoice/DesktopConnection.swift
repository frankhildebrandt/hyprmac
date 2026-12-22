import AppKit
import HyprDictation
import HyprIPC

extension VoiceHost {
  @objc func started(_ notification: Notification) {
    guard
      let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
      app.bundleIdentifier == VoicePeer.desktop.rawValue, !setup.trusted
    else { return }
    connectIfNeeded()
  }

  /// A signed HyprMac may already have Accessibility. Leave it stopped if it isn't running.
  func connectIfNeeded() {
    connecting?.cancel()
    connecting = nil
    let option = setup.settings.rightOption
    if runtime.link != nil {
      if !setup.trusted && option == linkedOption { return }
      runtime.link?.close()
    }
    guard !setup.trusted else { return }
    connecting = Task { [weak self] in
      guard let self else { return }
      for delay in [0, 150, 500, 1200] {
        do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
        guard !Task.isCancelled else { return }
        if let link = try? await VoiceLink.connect(rightOption: option) {
          guard !Task.isCancelled else { return link.close() }
          linkedOption = option
          setup.viaHyprMac = true
          runtime.attach(link) { [weak self] in
            self?.linkedOption = nil
            self?.setup.viaHyprMac = false
          }
          link.action = { [weak self] command in
            guard let self, self.setup.settings.rightOption else { return }
            self.perform(command, held: true)
          }
          if runtime.state.failure == .accessibility { runtime.state.failure = nil }
          present()
          break
        }
        if NSRunningApplication.runningApplications(
          withBundleIdentifier: VoicePeer.desktop.rawValue
        ).isEmpty {
          break
        }
      }
      guard !Task.isCancelled else { return }
      connecting = nil
      finishSetup()
    }
  }
}
