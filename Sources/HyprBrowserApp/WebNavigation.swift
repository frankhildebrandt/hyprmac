import Foundation
import WebKit

extension WebKitPage: WKNavigationDelegate {
  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction
  ) async -> WKNavigationActionPolicy {
    guard let url = action.request.url, environment.allows(url) else { return .cancel }
    let target: Navigation.Target =
      action.targetFrame.map { $0.isMainFrame ? .main : .subframe } ?? .newWindow
    switch Navigation.route(url, target: target) {
    case .allow:
      if target == .main { load.begin(url.absoluteString) }
      return .allow
    case .cancel: return .cancel
    case .openTab(let address):
      if action.request.httpMethod == "GET" { send(self, .open(address)) }
      return .cancel
    }
  }

  func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
    failure = nil
    loading = true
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
    if (error as? URLError)?.code == .cancelled { return }
    failure = error.localizedDescription
    loading = false
  }
}
