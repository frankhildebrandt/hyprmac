import Foundation
import WebKit

/// Serves the bundled stage, the installed add-ons and the shown pictures to WebKit. Nothing else is reachable.
@MainActor final class StageFiles: NSObject, WKURLSchemeHandler {
  static let scheme = "avatar"
  static let page = URL(string: "avatar://stage/index.html")

  private static let types = [
    "index.html": "text/html", "stage.css": "text/css", "stage.js": "text/javascript",
  ]
  private let directory: URL
  private let addons: URL?
  private let pictures: URL?

  init(directory: URL, addons: URL?, pictures: URL?) {
    self.directory = directory
    self.addons = addons
    self.pictures = pictures
  }

  func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
    guard let url = task.request.url, let (file, type) = resolve(url.path),
      let data = try? Data(contentsOf: file),
      let response = HTTPURLResponse(
        url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": type])
    else { return task.didFailWithError(URLError(.fileDoesNotExist)) }
    task.didReceive(response)
    task.didReceive(data)
    task.didFinish()
  }

  func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}

  /// An add-on file has the path /addons/ID/revision/file. The revision only defeats caches.
  func resolve(_ path: String) -> (file: URL, type: String)? {
    let parts = path.split(separator: "/").map(String.init)
    if parts.count == 1, let type = Self.types[parts[0]] {
      return (directory.appending(path: parts[0]), type)
    }
    guard !parts.contains(where: { $0.hasPrefix(".") }) else { return nil }
    let kind = URL(filePath: path).pathExtension.lowercased()
    if let pictures, parts.count == 2, PictureStore.Place(rawValue: parts[0]) != nil,
      let type = PictureStore.types[kind]
    {
      return (pictures.appending(path: parts.joined(separator: "/")), type)
    }
    guard let addons, parts.count > 3, parts[0] == "addons", let type = AddonFolder.served[kind]
    else { return nil }
    let file = ([parts[1]] + parts.dropFirst(3)).joined(separator: "/")
    return (addons.appending(path: file), type)
  }
}
