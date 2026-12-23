import HyprAvatarControl
import WebKit

/// Receives how much space an add-on takes. The page can send nothing but its source and six numbers.
@MainActor final class StageSizes: NSObject, WKScriptMessageHandler {
  static let name = "size"
  var measured: (String, Box) -> Void = { _, _ in }

  func userContentController(
    _ controller: WKUserContentController, didReceive message: WKScriptMessage
  ) {
    guard let body = message.body as? [String: Any], let source = body["source"] as? String,
      let size = (body["size"] as? [Double]).flatMap(Box.init)
    else { return }
    measured(source, size)
  }
}
