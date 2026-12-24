import WebKit

/// Collects what went wrong in an add-on or in a change of the scene. This channel accepts only a source and a short text.
@MainActor final class StageProblems: NSObject, WKScriptMessageHandler {
  static let name = "problem"

  /// Peer connections are the one way to the network that the content policy does not cover.
  static let isolation = """
    for (const name of ["RTCPeerConnection", "webkitRTCPeerConnection"]) {
      Object.defineProperty(globalThis, name, { value: undefined })
    }
    """

  private var messages: [String: String] = [:]
  /// Counts the states that the page has got, because the failure of an earlier one may arrive late.
  private var number = 0
  /// Why the page could not show the last state.
  private(set) var scene: String?
  /// Called with the reason if the page could not show a state.
  var failed: (String) -> Void = { _ in }

  /// The number of another state for the page.
  func next() -> Int {
    scene = nil
    number += 1
    return number
  }

  /// Only the shown versions count. A corrected add-on has a new source.
  func current(in state: StageState?) -> [String: String] {
    guard let state else { return [:] }
    var problems: [String: String] = [:]
    for item in state.sources {
      if let source = item.source, let message = messages[source] { problems[item.addon] = message }
    }
    if let design = state.design {
      problems[design.addon] = design.look.files.compactMap { messages[$0] }.first
    }
    return problems
  }

  func userContentController(
    _ controller: WKUserContentController, didReceive message: WKScriptMessage
  ) {
    guard let body = message.body as? [String: String], let source = body["source"],
      let text = body["message"].map({ String($0.prefix(1000)) })
    else { return }
    if source.hasPrefix("stage ") {
      guard source == "stage \(number)" else { return }
      scene = text
      failed(text)
    } else if messages[source] != nil || messages.count < 256 {
      messages[String(source.prefix(256))] = text
    }
  }
}
