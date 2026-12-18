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
      reject(policy, target: target)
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
    guard environment.allows(item.url) else { return false }
    let policy = Navigation.route(item.url, target: .main, pin: currentPin(), source: load.source)
    guard policy == .allow else {
      reject(policy)
      return false
    }
    if willUseInstantBack {
      load.begin(item.url.absoluteString, restoring: true)
      showPinNotice = false
    }
    return true
  }

  func webView(
    _ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!
  ) {
    guard load.isCurrent(navigation), let url = webView.url else { return }
    guard allowsResponse(url) else {
      webView.stopLoading()
      return
    }
    if currentPin() != nil { load.begin(url.absoluteString) }
  }

  /// A late redirect or response must never resume a blocked main-frame request.
  private func allowsResponse(_ url: URL?) -> Bool {
    let allowedURL = url.flatMap { environment.allows($0) ? $0 : nil }
    guard let pin = currentPin() else {
      return Navigation.route(allowedURL, target: .main) == .allow
    }
    let policy = load.responsePolicy(allowedURL, in: pin)
    if policy != .allow { reject(policy) }
    return policy == .allow
  }

  private func reject(_ policy: Navigation, target: Navigation.Target = .main) {
    guard load.reject(policy, target: target, pinStart: currentPin()?.start) else { return }
    showPinNotice = true
    loading = false
  }

  func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
    load.started(navigation)
    failure = nil
    loading = true
  }

  func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
    guard load.isCurrent(navigation), let url = webView.url, environment.allows(url),
      url.absoluteString != "about:blank",
      Navigation.route(url, target: .main, pin: currentPin(), source: load.source) == .allow
    else { return }
    if let event = load.committed(address: url.absoluteString, title: "") {
      send(self, event)
    }
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    guard load.finish(navigation) else { return }
    update()
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error)
  {
    failed(error, for: navigation)
  }

  func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: any Error
  ) {
    failed(error, for: navigation)
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    failure = { text in text("Web content stopped. Reload this page to continue.") }
    loading = false
  }

  private func failed(_ error: any Error, for navigation: WKNavigation?) {
    guard load.isCurrent(navigation) else { return }
    guard let message = load.failure(error, for: navigation) else {
      update()
      return
    }
    failure = { _ in message }
    loading = false
  }
}
