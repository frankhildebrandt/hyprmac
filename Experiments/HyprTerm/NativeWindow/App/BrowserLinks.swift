import AppKit
import TerminalWindow

extension TerminalAlerts {
  /// Only a local Command-click can reach this prompt. The displayed URL is the one sent.
  func openLink(_ link: TerminalLink) {
    guard window.isKeyWindow, window.attachedSheet == nil else { return }
    guard link.needsConfirmation else {
      send(link, confirmed: false)
      return
    }
    let alert = NSAlert()
    alert.messageText = settings.text("Open this link in HyprBrowser?")
    alert.informativeText = settings.text(
      "The link text differs from its destination. Check the address before opening it.")
    alert.accessoryView = Self.destination(link.address)
    alert.addButton(withTitle: settings.text("Cancel"))
    alert.addButton(withTitle: settings.text("Open in HyprBrowser"))
    alert.beginSheetModal(for: window) { response in
      if response == .alertSecondButtonReturn { send(link, confirmed: true) }
    }
  }

  private static func destination(_ address: String) -> NSView {
    let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 380, height: 90))
    scroll.hasVerticalScroller = true
    let text = NSTextView(frame: NSRect(origin: .zero, size: scroll.contentSize))
    text.isEditable = false
    text.isSelectable = true
    text.isVerticallyResizable = true
    text.textContainer?.widthTracksTextView = true
    text.textContainer?.lineBreakMode = .byCharWrapping
    text.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
    text.string = address
    scroll.documentView = text
    return scroll
  }

  private func send(_ link: TerminalLink, confirmed: Bool) {
    Task { @MainActor in
      do {
        try await link.open(
          in: settings.linkTarget, confirmed: confirmed, launch: Self.launchBrowser)
      } catch {
        guard window.isVisible, window.attachedSheet == nil else { return }
        let alert = NSAlert()
        alert.messageText = settings.text("HyprBrowser did not confirm opening the link.")
        alert.informativeText = settings.text(
          "Check whether a window opened and whether the latest HyprBrowser is installed.")
        _ = await alert.beginSheetModal(for: window)
      }
    }
  }

  private static func launchBrowser() async throws {
    let id = "de.frankhildebrandt.HyprBrowser"
    if NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: {
      !$0.isTerminated
    }) {
      return
    }
    let installed = URL(filePath: "/Applications/HyprBrowser.app", directoryHint: .isDirectory)
    guard Bundle(url: installed)?.bundleIdentifier == id else {
      throw CocoaError(.fileNoSuchFile)
    }
    let options = NSWorkspace.OpenConfiguration()
    options.activates = false
    options.createsNewApplicationInstance = false
    options.arguments = ["--await-activation"]
    _ = try await NSWorkspace.shared.openApplication(at: installed, configuration: options)
  }
}
