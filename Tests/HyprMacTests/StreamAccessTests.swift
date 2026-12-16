import AppKit
import ApplicationServices
import Testing

@testable import HyprMacKit

private func testWindow() -> NativeWindow {
  NativeWindow(
    element: AXUIElementCreateApplication(getpid()), pid: getpid(), number: 42, id: "example",
    bundle: "org.example.chat", title: "", frame: .zero, minimized: false)
}

@Test @MainActor func deniedCaptureRemainsInactiveWithoutRequestingPermission() async {
  var checks = 0
  let streams = WindowStreams(preflight: {
    checks += 1
    return false
  })
  #expect(streams.prepare([:], changes: [:], animation: Animation()).isEmpty)
  #expect(checks == 0)
  let window = testWindow()
  let prepared = streams.prepare(
    [window.id: window], changes: [window.id: CGRect(x: 0, y: 0, width: 400, height: 300)],
    animation: Animation())
  let status = streams.status(apps: [window.bundle])
  #expect(checks == 1)
  #expect(status["permission"] as? String == "denied")
  #expect(status["active"] as? Int == 0)
  #expect(await streams.previews.ready(window.id, prepared[window.id]) == nil)
}

@Test func anOverlayCannotExposeAnObscuredWindowOrAReusedWindowNumber() {
  let target = CGRect(x: 0, y: 0, width: 720, height: 900)
  let tile = StreamScene.Window(number: 21, pid: 7, frame: target)
  let front = StreamScene.Window(number: 22, pid: 8, frame: target.offsetBy(dx: 600, dy: 0))
  let neighbor = StreamScene.Window(number: 23, pid: 9, frame: target.offsetBy(dx: 720, dy: 0))
  let visible = StreamScene(windows: [neighbor, tile, front])
  #expect(visible.uncoveredFrame(number: 21, pid: 7) == target)
  #expect(visible.uncoveredFrame(number: 21, pid: 42) == nil)
  let hidden = StreamScene(windows: [front, tile])
  #expect(hidden.uncoveredFrame(number: 21, pid: 7) == nil)
}

@Test func onlyOnScreenAppWindowsParticipateInTheStreamScene() {
  let bounds = CGRect(x: 0, y: 0, width: 720, height: 900)
  func window(_ pid: Int, layer: Int = 0, visible: Bool = true, alpha: Double = 1) -> Object {
    [
      kCGWindowNumber as String: UInt32(pid), kCGWindowOwnerPID as String: pid_t(pid),
      kCGWindowBounds as String: bounds.dictionaryRepresentation, kCGWindowLayer as String: layer,
      kCGWindowAlpha as String: alpha, kCGWindowIsOnscreen as String: visible,
    ]
  }
  let scene = StreamScene(
    info: [
      window(1), window(2, layer: 20), window(3, visible: false), window(4, alpha: 0),
      window(5), [:], window(6),
    ], excluding: 1)
  #expect(scene.windows.map(\.number) == [5, 6])
}

@Test func titleBarSurfacesCanBelongToTheWindowButDialogsStillCoverIt() {
  let bounds = CGRect(x: 8, y: 38, width: 1908, height: 1487)
  let tile = StreamScene.Window(number: 21, pid: 7, frame: bounds)
  let buttons = CGRect(x: 14, y: 44, width: 66, height: 20)
  func visible(_ rect: CGRect, pid: pid_t) -> Bool {
    let child = StreamScene.Window(number: 22, pid: pid, frame: rect)
    let scene = StreamScene(windows: [child, tile])
    return scene.uncoveredFrame(number: 21, pid: 7, titleBarHeight: 28) == bounds
  }
  #expect(visible(buttons, pid: 7))
  #expect(!visible(buttons, pid: 8))
  #expect(!visible(buttons.offsetBy(dx: 30, dy: 80), pid: 7))
  #expect(!visible(bounds.insetBy(dx: 120, dy: 80), pid: 7))
}

@Test @MainActor func idleCaptureHasNoWindowsOrPanels() {
  let streams = WindowStreams()
  let status = streams.status(apps: [])
  #expect(status["panels"] as? Int == 0)
  #expect(status["active"] as? Int == 0)
  #expect(status["presenting"] as? Int == 0)
}

@Test @MainActor func displayAndNativeSpaceChangesInvalidateTheLastCaptureSessionImmediately() {
  let streams = WindowStreams(preflight: { false })
  let window = testWindow()
  let workspace = NotificationCenter()
  let application = NotificationCenter()
  streams.observeDisplays(workspace: workspace, application: application)
  for (center, name) in [
    (workspace, NSWorkspace.activeSpaceDidChangeNotification),
    (application, NSApplication.didChangeScreenParametersNotification),
  ] {
    _ = streams.prepare([window.id: window], changes: [:], animation: Animation())
    #expect(streams.needsScreenAccess)
    center.post(name: name, object: nil)
    #expect(!streams.needsScreenAccess)
    #expect(streams.status(apps: [window.bundle])["permission"] as? String == "idle")
  }
}
