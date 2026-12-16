import AppKit

extension NativeWindow {
  func move(to target: CGRect, animation: Animation) async -> Placement? {
    guard !Task.isCancelled, let from = element.axFrame else { return nil }
    if from.matches(target) { return Placement(target: target, first: from) }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.2)
    let system = app.attribute("AXEnhancedUserInterface") as? Bool == true
    let accepted = await apply(
      WindowTransition(from: from, to: target), system: system, animation: animation)
    guard !Task.isCancelled, let actual = element.axFrame else { return nil }
    if actual.matches(target) { return Placement(target: target, first: actual) }

    try? await Task.sleep(for: .milliseconds(80))
    guard !Task.isCancelled, let first = element.axFrame else { return nil }
    if first.matches(target) { return Placement(target: target, first: first) }
    let retried = await apply(
      WindowTransition(from: first, to: target), system: system, animation: nil)
    try? await Task.sleep(for: .milliseconds(80))
    guard !Task.isCancelled, let final = element.axFrame else { return nil }
    guard accepted && retried else { return Placement(target: target, first: final) }
    return Placement(target: target, first: first, retry: final)
  }

  /// Only successful size writes can be evidence for a minimum size.
  private func apply(_ transition: WindowTransition, system: Bool, animation: Animation?) async
    -> Bool
  {
    var previous = transition.from
    var resized = false
    func write(_ frame: CGRect) {
      if previous.size != frame.size {
        resized = element.setSize(frame.size) == .success
      }
      if !Task.isCancelled, previous.origin != frame.origin {
        _ = element.setPosition(frame.origin)
      }
      previous = frame
    }
    if system {
      let number = element.number
      for frame in transition.systemFrames {
        guard !Task.isCancelled else { return false }
        write(frame)
        await waitForPresentation(number, frame)
      }
    } else {
      let from = transition.from
      let to = transition.to
      let duration = Double(animation?.duration(from, to) ?? 0) / 1000
      let start = CACurrentMediaTime()
      while !Task.isCancelled {
        let progress = duration == 0 ? 1 : (CACurrentMediaTime() - start) / duration
        write(animation?.frame(from, to, progress: progress) ?? to)
        if progress >= 1 { break }
        try? await Task.sleep(for: .milliseconds(15))
      }
    }
    return resized
  }

  /// AX can already report the destination while WindowServer is still moving the window.
  private func waitForPresentation(_ id: CGWindowID?, _ frame: CGRect) async {
    for _ in 0..<20 {
      guard !Task.isCancelled else { return }
      if let id,
        let windows = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]],
        let bounds = windows.first?[kCGWindowBounds as String] as? NSDictionary,
        let actual = CGRect(dictionaryRepresentation: bounds), actual == frame
      {
        return
      }
      try? await Task.sleep(for: .milliseconds(20))
    }
  }
}
