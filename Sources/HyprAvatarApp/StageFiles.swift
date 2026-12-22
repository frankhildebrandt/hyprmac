import Foundation
import WebKit

/// Serves the three bundled stage files to WebKit. Nothing else is reachable from the page.
@MainActor final class StageFiles: NSObject, WKURLSchemeHandler {
  static let scheme = "avatar"
  static let page = URL(string: "avatar://stage/index.html")

  private static let types = [
    "index.html": "text/html", "stage.css": "text/css", "stage.js": "text/javascript",
  ]
  private let directory: URL

  init(directory: URL) { self.directory = directory }

  func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
    guard let url = task.request.url, let type = Self.types[url.lastPathComponent],
      let data = try? Data(contentsOf: directory.appending(path: url.lastPathComponent)),
      let response = HTTPURLResponse(
        url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": type])
    else { return task.didFailWithError(URLError(.fileDoesNotExist)) }
    task.didReceive(response)
    task.didReceive(data)
    task.didFinish()
  }

  func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}
}
