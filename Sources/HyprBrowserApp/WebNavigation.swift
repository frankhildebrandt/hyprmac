import Foundation
import WebKit

extension WebKitPage: WKNavigationDelegate {
  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction
  ) async -> WKNavigationActionPolicy {
    guard let url = action.request.url, environment.allows(url) else { return .cancel }
    let target: Navigation.Target =
      action.targetFrame.map { $0.isMainFrame ? .main : .subframe } ?? .newWindow
    let pin = target == .subframe ? nil : currentPin()
    let isLink = action.navigationType == .linkActivated
    var activation: String?
    if pin != nil && isLink {
      activation = await PinLink.take(in: action.sourceFrame, of: webView)
      guard currentPin() == pin else { return .cancel }
    }
    let policy = Navigation.route(
      url, target: target, pin: pin, source: load.source,
      isLink: isLink && !action.isContentRuleListRedirect && !action.shouldPerformDownload,
      method: action.request.httpMethod, activatedLink: activation)
    switch policy {
    case .allow:
      if target == .main {
        load.begin(url.absoluteString)
        showPinNotice = false
      }
      return .allow
    case .blocked, .cancel:
      if target == .main { blockPinNavigation() }
      return .cancel
    case .openTab(let address):
      send(self, .open(address))
      return .cancel
    }
  }

  func webView(
    _ webView: WKWebView, decidePolicyFor response: WKNavigationResponse
  ) async -> WKNavigationResponsePolicy {
    if response.isForMainFrame, !allowsResponse(response.response.url) { return .cancel }
    return response.canShowMIMEType ? .allow : .cancel
  }

  func webView(
    _ webView: WKWebView, shouldGoTo item: WKBackForwardListItem, willUseInstantBack: Bool
  ) async -> Bool {
    guard let pin = currentPin() else { return true }
    guard environment.allows(item.url),
      Navigation.route(item.url, target: .main, pin: pin, source: load.source) == .allow
    else {
      blockPinNavigation()
      return false
    }
    return true
  }

  func webView(
    _ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!
  ) {
    guard let url = webView.url else { return }
    guard allowsResponse(url) else {
      webView.stopLoading()
      return
    }
    if currentPin() != nil { load.begin(url.absoluteString) }
  }

  /// A late redirect or response must never resume a blocked main-frame request.
  private func allowsResponse(_ url: URL?) -> Bool {
    guard let pin = currentPin() else { return true }
    guard let url, environment.allows(url), load.acceptsResponse(url, in: pin) else {
      blockPinNavigation()
      return false
    }
    return true
  }

  private func blockPinNavigation() {
    guard let pin = currentPin() else { return }
    load.blockPinNavigation(start: pin.start)
    showPinNotice = true
    loading = false
  }

  func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
    failure = nil
    loading = true
  }

  func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
    guard let url = webView.url, environment.allows(url), url.absoluteString != "about:blank",
      Navigation.route(url, target: .main, pin: currentPin(), source: load.source) == .allow
    else { return }
    if let event = load.completed(address: url.absoluteString, title: "") {
      send(self, event)
    }
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    update()
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error)
  {
    failed(error)
  }

  func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: any Error
  ) {
    failed(error)
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    failure = "Web content stopped. Reload this page to continue."
    loading = false
  }

  private func failed(_ error: any Error) {
    if load.pinBlocked || (error as? URLError)?.code == .cancelled { return }
    failure = error.localizedDescription
    loading = false
  }
}
