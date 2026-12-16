import AppKit

@MainActor
enum SkyLightExperiment {
  static func run() async {
    guard let screen = NSScreen.screens.first, CGPreflightScreenCaptureAccess(),
      AXIsProcessTrusted()
    else { fail("A display, Screen Recording and Accessibility are required.") }
    let frame = Scenario.move.frames(in: screen.visibleFrame)[0].from
    let sample = VisibilitySample(frame: frame, screenTop: screen.frame.maxY)
    let background = NSWindow(
      contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    background.backgroundColor = .white
    background.ignoresMouseEvents = true
    background.orderFrontRegardless()
    do {
      let white = try await sample.brightness()
      print("background_gray=\(white)")
      guard white > 220 else { fail("Test background obstructed.") }

      let control = makeWindow(number: 0, title: "SkyLight · control", frame: frame)
      try await probe(id: CGWindowID(control.windowNumber), owner: getpid(), sample: sample)
      control.orderOut(nil)

      let helper = AXWindow(scenario: .move, screen: screen)
      defer { helper.stop() }
      let pid = helper.processID
      try await probe(id: helperID(pid: pid), owner: pid, sample: sample)
    } catch {
      fail("SkyLight experiment failed: \(error)")
    }
    background.orderOut(nil)
    exit(0)
  }

  private static func helperID(pid: pid_t) -> CGWindowID {
    let list = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
    let windows = list?.filter {
      $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0
    }
    guard windows?.count == 1, let id = windows?.first?[kCGWindowNumber as String] as? CGWindowID
    else { fail("Expected one helper window.") }
    return id
  }

  private static func probe(id: CGWindowID, owner: pid_t, sample: VisibilitySample) async throws {
    let baseline = try await sample.brightness()
    guard let original = state(id, owner: owner),
      let edge = NSScreen.screens.map(\.frame.maxX).max()
    else { fail("Test window or display unavailable.") }
    let api = SkyLight(id: id, origin: original.bounds.origin, parkingX: edge + 100)
    print("target=\(owner == getpid() ? "control" : "helper") gray=\(baseline)")
    guard baseline < 80 else { fail("Dark test patch unavailable.") }
    for operation in SkyLight.Operation.allCases {
      guard state(id, owner: owner) == original else { fail("Test window changed.") }
      let hide = api.apply(operation, hide: true)
      let gray = try await sample.brightness()
      let observed = state(id, owner: owner)
      let restore = api.apply(operation, hide: false)
      let restored = try await sample.brightness()
      let details =
        observed.map { "on_screen=\($0.onScreen) alpha=\($0.alpha) origin=\($0.bounds.origin)" }
        ?? "unlisted"
      print(
        "\(operation.rawValue) hide=\(hide) gray=\(gray) \(details) restore=\(restore) restored_gray=\(restored)"
      )
      guard abs(Int(restored) - Int(baseline)) <= 10, state(id, owner: owner) == original
      else { fail("Restoration failed.") }
    }
  }

  private struct State: Equatable {
    let bounds: CGRect
    let alpha: Double
    let onScreen: Bool
  }

  private static func state(_ id: CGWindowID, owner: pid_t) -> State? {
    let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]]
    guard let entry = list?.first else { return nil }
    guard entry[kCGWindowOwnerPID as String] as? pid_t == owner else { fail("Owner changed.") }
    guard let rect = entry[kCGWindowBounds as String] as? NSDictionary,
      let bounds = CGRect(dictionaryRepresentation: rect),
      let alpha = entry[kCGWindowAlpha as String] as? Double
    else { fail("Missing window metadata.") }
    return State(
      bounds: bounds, alpha: alpha, onScreen: entry[kCGWindowIsOnscreen as String] as? Bool ?? false
    )
  }
}
