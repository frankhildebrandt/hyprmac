import AppKit

@MainActor enum Fixture {
  /// Stay an accessory so a production manager ignores the fixture's windows.
  static func run(allDisplays: Bool) {
    guard ProcessInfo.processInfo.environment["HYPRMAC_TEST_SESSION"] != nil,
      let screen = NSScreen.screens.first
    else { exit(1) }
    let screens = allDisplays ? NSScreen.screens : [screen]
    let windows = screens.flatMap { screen in
      (0..<2).map { index in
        let frame = CGRect(
          x: screen.visibleFrame.minX + 80 + CGFloat(index * 280),
          y: screen.visibleFrame.minY + 120,
          width: 360, height: 300)
        let window = NSWindow(
          contentRect: frame, styleMask: [.titled, .miniaturizable, .resizable, .closable],
          backing: .buffered, defer: false)
        window.title = "HyprMac Test " + String(index)
        if allDisplays {
          window.setFrame(frame, display: true)
        } else {
          window.minSize.width = (screen.visibleFrame.width * 0.35).rounded()
        }
        window.orderFrontRegardless()
        return window
      }
    }
    let extra = NSWindow(
      contentRect: windows[0].frame, styleMask: [.titled, .miniaturizable, .resizable, .closable],
      backing: .buffered, defer: false)
    extra.title = "HyprMac Test Extra"
    extra.minSize.width = (screen.visibleFrame.width * 0.75).rounded()
    extra.isReleasedWhenClosed = false
    signal(SIGALRM, SIG_IGN)
    let move = DispatchSource.makeSignalSource(signal: SIGALRM, queue: .main)
    move.setEventHandler {
      windows[0].setFrameOrigin(windows[1].frame.origin)
    }
    move.resume()
    signal(SIGUSR1, SIG_IGN)
    let toggle = DispatchSource.makeSignalSource(signal: SIGUSR1, queue: .main)
    toggle.setEventHandler {
      if allDisplays, windows.count >= 4 {
        windows[0].setFrame(windows[2].frame, display: true)
        return
      }
      if extra.isVisible { extra.close() } else { extra.orderFrontRegardless() }
    }
    toggle.resume()
    signal(SIGUSR2, SIG_IGN)
    let minimize = DispatchSource.makeSignalSource(signal: SIGUSR2, queue: .main)
    minimize.setEventHandler {
      if allDisplays {
        let pinned = windows[0].collectionBehavior.contains(.canJoinAllSpaces)
        windows[0].collectionBehavior = pinned ? .managed : .canJoinAllSpaces
      } else {
        windows[0].miniaturize(nil)
      }
    }
    minimize.resume()
    signal(SIGWINCH, SIG_IGN)
    let resize = DispatchSource.makeSignalSource(signal: SIGWINCH, queue: .main)
    resize.setEventHandler {
      var frame = windows[0].frame
      if frame.midX > screen.visibleFrame.midX { frame.origin.x -= 80 }
      frame.size.width += 80
      windows[0].setFrame(frame, display: true)
    }
    resize.resume()
    signal(SIGURG, SIG_IGN)
    let visibility = DispatchSource.makeSignalSource(signal: SIGURG, queue: .main)
    visibility.setEventHandler {
      if NSApp.isHidden { NSApp.unhideWithoutActivation() } else { NSApp.hide(nil) }
    }
    visibility.resume()
    let parent = getppid()
    Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in
      if getppid() != parent || parent == 1 { exit(0) }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 90) { exit(1) }
    withExtendedLifetime((windows, toggle, minimize, visibility, move, resize)) { NSApp.run() }
  }
}
