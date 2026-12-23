import WebKit

/// Collects what went wrong in an add-on. The page can send nothing but these short texts.
@MainActor final class StageProblems: NSObject, WKScriptMessageHandler {
  static let name = "problem"

  /// Peer connections are the one way to the network that the content policy does not cover.
  static let isolation = """
    for (const name of ["RTCPeerConnection", "webkitRTCPeerConnection"]) {
      Object.defineProperty(globalThis, name, { value: undefined })
    }
    """

  private var messages: [String: String] = [:]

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
      let text = body["message"], messages[source] != nil || messages.count < 256
    else { return }
    messages[String(source.prefix(256))] = String(text.prefix(1000))
  }
}
