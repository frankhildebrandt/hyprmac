import AppKit

@main
struct WindowAnimation {
  @MainActor static func main() {
    var args = Array(CommandLine.arguments.dropFirst())
    if args == ["--help"] {
      print("WindowAnimation [--ax] [move|resize|reverse|swap|grid] [duration-ms] [ease|linear]")
      print("Defaults: reverse 650 ease. --ax uses a separate helper for move, resize or reverse.")
      print("WindowAnimation --park (test a helper window at display corners via Accessibility)")
      print(
        "WindowAnimation --skylight (test own and helper windows, requires Screen Recording and AX)"
      )
      print(
        "WindowAnimation --live DISPLAY MS ID1 ID2 ID3 (temporarily rearranges three real windows)")
      print("WindowAnimation --park-overlay (test corner masks, requires Screen Recording and AX)")
      print("WindowAnimation --park-stream (test streamed masks over moving stripes)")
      print("WindowAnimation --park-adaptive (compare continuous and adaptive masks)")
      print(
        "Use --snapshot (on demand) or --stream (prewarmed) for previews. Screen Recording required."
      )
      return
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    if args == ["--skylight"] {
      Task { await SkyLightExperiment.run() }
      app.run()
      return
    }
    if args == ["--park"] {
      Task { await ParkingExperiment.run() }
      app.run()
      return
    }
    if args.count == 1, let mode = ParkingOverlayExperiment.Mode(rawValue: args[0]) {
      Task { await ParkingOverlayExperiment.run(mode: mode) }
      app.run()
      return
    }
    if let flag = args.first, let mode = LiveExperiment.Mode(rawValue: flag) {
      let arguments = Array(args.dropFirst())
      DispatchQueue.main.async { LiveExperiment(arguments: arguments, mode: mode).run() }
      app.run()
      return
    }
    let fixture = args.first == "--fixture"
    let useAX = args.first == "--ax"
    if fixture || useAX { args.removeFirst() }
    guard args.count <= 3,
      let scenario = Scenario(rawValue: args.first ?? "reverse"),
      let ms = Int(args.dropFirst().first ?? "650"), (50...5000).contains(ms),
      let curve = Motion.Curve(rawValue: args.dropFirst(2).first ?? "ease")
    else { fail("Invalid arguments. See --help.") }

    DispatchQueue.main.async {
      guard let screen = NSScreen.screens.first else { fail("No display available.") }
      if fixture {
        showFixture(scenario, screen: screen)
        return
      }
      let helper = useAX ? AXWindow(scenario: scenario, screen: screen) : nil
      Experiment(
        scenario: scenario, screen: screen, duration: Double(ms) / 1000, curve: curve,
        helper: helper
      ).run()
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 15) { fail("Experiment timed out.") }
    app.run()
  }

  @MainActor private static func showFixture(_ scenario: Scenario, screen: NSScreen) {
    let frame = scenario.frames(in: screen.visibleFrame)[0].from
    let window = makeWindow(number: 0, title: "AX · \(scenario.rawValue)", frame: frame)
    let parent = getppid()
    Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in
      if getppid() != parent || parent == 1 { exit(0) }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 12) {
      window.orderOut(nil)
      exit(1)
    }
  }
}

func fail(_ message: String) -> Never {
  FileHandle.standardError.write(Data((message + "\n").utf8))
  exit(1)
}
