import Foundation
import HyprAvatarControl
import HyprIPC
import WebKit

/// Draws the scene. The page keeps no state of its own, so it can be reloaded at any time.
@MainActor final class StageView: NSObject, WKNavigationDelegate {
  enum Phase: Equatable {
    case loading, ready
    case failed(String)

    var label: String {
      switch self {
      case .loading: "loading"
      case .ready: "ready"
      case .failed: "failed"
      }
    }
  }

  let view: WKWebView
  private let files: StageFiles
  private(set) var phase = Phase.loading { didSet { output.offer(isOpen && phase == .ready) } }
  private let problems = StageProblems()
  private let sizes = StageSizes()
  /// Gives the stage to BetterCam as the picture of a camera.
  let output: CameraOutput
  private var current: StageState?
  /// Mouth shapes for which the page has had no time yet.
  private var unheard: [String: Double]?
  private var isHearing = false

  /// Whether somebody can see the stage. The camera is off without it.
  var isOpen = true {
    didSet {
      followCamera()
      output.offer(isOpen && phase == .ready)
    }
  }

  init(files: URL, addons: URL? = nil, pictures: URL? = nil, betterCam: URL? = nil) {
    self.files = StageFiles(
      directory: files, addons: addons, pictures: pictures, betterCam: betterCam)
    output = CameraOutput(socket: betterCam?.appending(path: "output.sock"))
    let configuration = WKWebViewConfiguration()
    // A covered stage would otherwise fall behind the live camera.
    configuration.preferences.inactiveSchedulingPolicy = .none
    configuration.websiteDataStore = .nonPersistent()
    configuration.setURLSchemeHandler(self.files, forURLScheme: StageFiles.scheme)
    configuration.userContentController.addUserScript(
      WKUserScript(
        source: StageProblems.isolation, injectionTime: .atDocumentStart, forMainFrameOnly: false))
    configuration.userContentController.add(problems, name: StageProblems.name)
    configuration.userContentController.add(sizes, name: StageSizes.name)
    configuration.userContentController.addScriptMessageHandler(
      output, contentWorld: .page, name: CameraOutput.name)
    view = StageWebView(
      frame: CGRect(x: 0, y: 0, width: 960, height: 640), configuration: configuration)
    super.init()
    view.navigationDelegate = self
    output.ordered = { [weak self] in self?.broadcast($0) }
    output.due = { [weak self] in self?.view.evaluateJavaScript("avatar.output.tick()") }
    load()
  }

  /// Called with the source and the size of every add-on before it appears.
  var measured: (String, Box) -> Void {
    get { sizes.measured }
    set { sizes.measured = newValue }
  }

  /// Called with the reason if the page could not show a state. It goes on with what it had before.
  var failed: (String) -> Void {
    get { problems.failed }
    set { problems.failed = newValue }
  }

  /// Why the stage does not draw, or why it could not show the last state.
  var problem: String? { if case .failed(let reason) = phase { reason } else { problems.scene } }

  /// Why shown add-ons failed, by their ID.
  var addonErrors: [String: String] { problems.current(in: current) }

  /// Passes on the pictures of BetterCam for the live figure.
  var camera: LiveCamera { files.camera }

  /// Passes on the movements of the person whom the figure mirrors.
  var face: LiveCamera { files.face }

  /// The live figure already is the person.
  private func followCamera() {
    let isLive = current?.figure.addon == AddonManifest.live
    camera.want(isOpen && isLive)
    face.want(isOpen && !isLive && current?.mirror == true)
  }

  func show(_ state: StageState) {
    current = state
    followCamera()
    guard phase == .ready else { return }
    Task { await send(state) }
  }

  /// Move the lips to what the microphone hears. A slow page skips to the newest sound.
  func hear(_ visemes: [String: Double]) {
    unheard = visemes
    guard phase == .ready, !isHearing else { return }
    isHearing = true
    Task {
      while let visemes = unheard {
        unheard = nil
        _ = try? await view.callAsyncJavaScript(
          "avatar.hear(visemes)", arguments: ["visemes": visemes], contentWorld: .page)
      }
      isHearing = false
    }
  }

  /// Draw for BetterCam in this format until there is none.
  private func broadcast(_ format: Message?) {
    let script = format == nil ? "avatar.output.stop()" : "avatar.output.start(format)"
    Task {
      do {
        _ = try await view.callAsyncJavaScript(
          script, arguments: format.map { ["format": $0] } ?? [:], contentWorld: .page)
      } catch { output.end() }
    }
  }

  /// Draw states at fixed times and return the last picture as PNG. This needs no window.
  func still(
    _ states: [(StageState, seconds: Double)], at seconds: Double, width: Int, height: Int
  ) async throws -> Data {
    let picture = try await view.callAsyncJavaScript(
      "return avatar.still(states, seconds, width, height)",
      arguments: [
        "states": states.map { [try $0.message(), $1] as [Any] }, "seconds": seconds,
        "width": width, "height": height,
      ], contentWorld: .page)
    return try Self.picture(picture)
  }

  /// What the stage shows right now, in the size of its window.
  func picture() async throws -> Data {
    guard phase == .ready else { throw CommandError("The stage is not ready") }
    return try Self.picture(
      await view.callAsyncJavaScript("return avatar.picture()", contentWorld: .page))
  }

  static func picture(_ picture: Any?) throws -> Data {
    guard let text = picture as? String, let comma = text.firstIndex(of: ","),
      let data = Data(base64Encoded: String(text[text.index(after: comma)...]))
    else { throw CommandError("The stage returned no picture") }
    return data
  }

  func load() {
    phase = .loading
    if let page = StageFiles.page { view.load(URLRequest(url: page)) }
  }

  /// Wait until the page draws. One that cannot start is an error.
  func waitUntilReady() async throws {
    while phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
    if case .failed(let reason) = phase { throw CommandError(reason) }
  }

  /// The page does not make anybody wait for a cut. It reports later if it could not show the state.
  private func send(_ state: StageState) async {
    do {
      _ = try await view.callAsyncJavaScript(
        "avatar.show(state, number)",
        arguments: ["state": state.message(), "number": problems.next()], contentWorld: .page)
    } catch { fail(error) }
  }

  private func start() async {
    if let current { await send(current) }
    guard phase == .loading else { return }
    do {
      _ = try await view.callAsyncJavaScript("avatar.start()", contentWorld: .page)
      phase = .ready
      if let current { await send(current) }
    } catch { fail(error) }
  }

  private func fail(_ error: any Error) {
    phase = .failed(Self.reason(error))
  }

  /// What the script says is more helpful than that it has failed.
  static func reason(_ error: any Error) -> String {
    let detail = (error as NSError).userInfo["WKJavaScriptExceptionMessage"] as? String
    return detail ?? error.localizedDescription
  }

  /// A reload clears the page. Its drawing and the scene start again when it has finished.
  func webView(
    _ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!
  ) { phase = .loading }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    Task { await start() }
  }

  func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: any Error
  ) { fail(error) }

  /// WebKit may end its process under memory pressure. The scene is still here.
  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { load() }

  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction
  ) async -> WKNavigationActionPolicy {
    action.request.url == StageFiles.page ? .allow : .cancel
  }
}
