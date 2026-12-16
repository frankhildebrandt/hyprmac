import AppKit

@MainActor
final class Experiment: NSObject {
  private let screen: NSScreen
  private let scenario: Scenario
  private let windows: [NSWindow]
  private let helper: AXWindow?
  private var motions: [Motion]
  private var turnaroundDistance: CGFloat?
  private var previousTick: Double?
  private var intervals: [Double] = []
  private var costs: [Double] = []

  init(
    scenario: Scenario, screen: NSScreen, duration: Double, curve: Motion.Curve, helper: AXWindow?
  ) {
    self.screen = screen
    self.scenario = scenario
    let frames = scenario.frames(in: screen.visibleFrame)
    self.helper = helper
    windows =
      helper == nil
      ? frames.enumerated().map { index, pair in
        makeWindow(number: index, title: scenario.rawValue, frame: pair.from)
      } : []
    let start = CACurrentMediaTime() + 0.35
    motions = frames.map {
      Motion(from: $0.from, to: $0.to, start: start, duration: duration, curve: curve)
    }
  }

  func run() {
    let link = screen.displayLink(target: self, selector: #selector(tick))
    link.add(to: .main, forMode: .common)
  }

  @objc private func tick(_ link: CADisplayLink) {
    let time = link.targetTimestamp
    guard time >= motions[0].start else { return }
    let now = CACurrentMediaTime()
    if let previousTick { intervals.append((now - previousTick) * 1000) }
    previousTick = now

    let turn =
      scenario == .reverse && turnaroundDistance == nil
      && time >= motions[0].start + motions[0].duration / 2
    if turn {
      motions = motions.map { $0.reversed(at: time) }
    }

    if let helper {
      helper.apply(motions[0].frame(at: time), resize: scenario == .resize)
    } else {
      for (window, motion) in zip(windows, motions) {
        window.setFrame(motion.frame(at: time), display: true, animate: false)
      }
    }
    costs.append((CACurrentMediaTime() - now) * 1000)
    if turn {
      let actual = helper?.frame() ?? windows[0].frame
      turnaroundDistance = abs(actual.minX - motions[0].to.minX)
    }

    if time >= motions[0].start + motions[0].duration {
      link.invalidate()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.finish() }
    }
  }

  private func finish() {
    let frames = helper.map { [$0.frame()] } ?? windows.map(\.frame)
    let errors = zip(frames, motions).map { frame, motion in
      let goal = motion.to
      return max(
        abs(frame.minX - goal.minX), abs(frame.minY - goal.minY),
        abs(frame.width - goal.width), abs(frame.height - goal.height))
    }
    let error = errors.max() ?? 0
    let mode = helper == nil ? "AppKit" : "AX"
    print(
      "\(mode) • \(scenario.rawValue) • \(frames.count) window(s) • \(screen.maximumFramesPerSecond) Hz max"
    )
    print("ticks=\(costs.count)  interval_p95_ms=\(p95(intervals))  apply_p95_ms=\(p95(costs))")
    print(String(format: "max_final_error_pt=%.2f", error))
    if let turnaroundDistance {
      print(String(format: "turnaround_distance_pt=%.2f", turnaroundDistance))
    }
    for window in windows { window.orderOut(nil) }
    helper?.stop()
    let stationary = turnaroundDistance.map { $0 <= 1 } ?? false
    exit(error > 1 || stationary ? 1 : 0)
  }
}
