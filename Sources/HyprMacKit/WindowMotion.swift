import AppKit

extension NativeWindow {
  func move(to target: CGRect, animation: Animation) async -> Placement? {
    guard !Task.isCancelled, let from = element.axFrame else { return nil }
    var result = Placement(target: target)
    if from.matches(target) {
      result.observe(from, resized: false)
      return result
    }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.2)
    let system = app.attribute("AXEnhancedUserInterface") as? Bool == true
    let accepted = await apply(
      WindowTransition(from: from, to: target), system: system, animation: animation)
    guard !Task.isCancelled else { return nil }
    let actual = element.axFrame
    if actual?.matches(target) == true {
      result.observe(actual, resized: accepted)
      return result
    }
    try? await Task.sleep(for: .milliseconds(80))
    guard !Task.isCancelled else { return nil }
    result.observe(element.axFrame, resized: accepted)
    AXUIElementSetMessagingTimeout(element, 0.6)
    defer { AXUIElementSetMessagingTimeout(element, 0.2) }
    while result.needsRetry && !Task.isCancelled {
      guard let start = result.frame ?? element.axFrame else { return nil }
      let resized = await apply(
        WindowTransition(from: start, to: target), system: system, animation: nil)
      try? await Task.sleep(for: .milliseconds(80))
      guard !Task.isCancelled else { return nil }
      result.observe(element.axFrame, resized: resized)
    }
    return result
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
