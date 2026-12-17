import AppKit

extension WindowEvents {
  /// Only the private fixture process can move test windows. No global input is synthesized.
  func installTestGestures(_ host: Host) {
    guard Paths.test != nil, host.testPID != nil,
      ProcessInfo.processInfo.environment["HYPRMAC_TEST_GESTURES"] == "1"
    else { return }
    for number in [SIGUSR1, SIGUSR2] {
      signal(number, SIG_IGN)
      let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
      source.setEventHandler { [weak host, weak self] in
        guard let self, let host, host.enabled else { return }
        if number == SIGUSR1, let first = host.native.values.min(by: { $0.number < $1.number }) {
          testButtonDown = true
          track(first, in: host)
        } else {
          testButtonDown = false
          guard let id = host.feedback.grabbed, let frame = host.native[id]?.element.axFrame else {
            return
          }
          host.feedback.stop()
          release(at: CGPoint(x: frame.midX, y: frame.midY))
          changed()
        }
      }
      testGestures.append(source)
      source.resume()
    }
  }
}
