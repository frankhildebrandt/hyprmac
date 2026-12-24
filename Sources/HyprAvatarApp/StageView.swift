import Foundation
import HyprAvatarControl
import HyprIPC
import WebKit

/// Draws the scene. The page keeps no state of its own, so it can be reloaded at any time.
@MainActor package final class StageView: NSObject, WKNavigationDelegate {
  package enum Phase: Equatable {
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

  package let view: WKWebView
  package private(set) var phase = Phase.loading
  private let problems = StageProblems()
  private let sizes = StageSizes()
  private var current: StageState?
  /// Mouth shapes for which the page has had no time yet.
  private var unheard: [String: Double]?
  private var isHearing = false

  package init(files: URL, addons: URL? = nil, pictures: URL? = nil) {
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = .nonPersistent()
    configuration.setURLSchemeHandler(
      StageFiles(directory: files, addons: addons, pictures: pictures),
      forURLScheme: StageFiles.scheme)
    configuration.userContentController.addUserScript(
      WKUserScript(
        source: StageProblems.isolation, injectionTime: .atDocumentStart, forMainFrameOnly: false))
    configuration.userContentController.add(problems, name: StageProblems.name)
    configuration.userContentController.add(sizes, name: StageSizes.name)
    view = StageWebView(
      frame: CGRect(x: 0, y: 0, width: 960, height: 640), configuration: configuration)
    super.init()
    view.navigationDelegate = self
    load()
  }

  /// Called with the source and the size of every add-on before it appears.
  package var measured: (String, Box) -> Void {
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
  package var addonErrors: [String: String] { problems.current(in: current) }

  package func show(_ state: StageState) {
    current = state
    guard phase == .ready else { return }
    Task { await send(state) }
  }

  /// Move the lips to what the microphone hears. A slow page skips to the newest sound.
  package func hear(_ visemes: [String: Double]) {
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

  /// Draw states at fixed times and return the last picture as PNG. This needs no window.
  package func still(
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
  package func picture() async throws -> Data {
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
  package func webView(
    _ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!
  ) { phase = .loading }

  package func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    Task { await start() }
  }

  package func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: any Error
  ) { fail(error) }

  /// WebKit may end its process under memory pressure. The scene is still here.
  package func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { load() }

  package func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction
  ) async -> WKNavigationActionPolicy {
    action.request.url == StageFiles.page ? .allow : .cancel
  }
}
