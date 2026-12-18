import WebKit

/// Keep the activation in the source document, outside the page's JavaScript namespace.
package enum PinLink {
  package static let install = """
    (() => {
      let pending = null;
      const capture = event => {
        pending = null;
        if (!event.isTrusted || (event.type === "auxclick" && event.button !== 1)) return;
        const link = event.composedPath().find(node =>
          node instanceof HTMLAnchorElement || node instanceof HTMLAreaElement);
        if (!link?.hasAttribute("href") || link.hasAttribute("download")) return;
        const href = link.href;
        pending = () => event.isTrusted && !event.defaultPrevented && link.href === href
          ? href : null;
      };
      addEventListener("click", capture, true);
      addEventListener("auxclick", capture, true);
      addEventListener("pagehide", () => { pending = null; }, true);
      globalThis.takeActivatedLink = () => {
        const take = pending;
        pending = null;
        return take ? take() : null;
      };
    })()
    """
  package static let consume = "globalThis.takeActivatedLink()"

  @MainActor private static let world = WKContentWorld.world(name: "HyprBrowser.PinLinks")

  @MainActor static func register(in configuration: WKWebViewConfiguration) {
    let script = WKUserScript(
      source: install, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: world)
    configuration.userContentController.addUserScript(script)
  }

  @MainActor static func take(in frame: WKFrameInfo, of webView: WKWebView) async -> String? {
    try? await webView.evaluateJavaScript(consume, in: frame, contentWorld: world) as? String
  }
}
