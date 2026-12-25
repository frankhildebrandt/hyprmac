import Foundation
import HyprAvatarControl
import WebKit

/// Serves the bundled stage with its own add-ons, the installed add-ons, the shown pictures and the live camera to
/// WebKit. Nothing else is reachable.
@MainActor final class StageFiles: NSObject, WKURLSchemeHandler {
  static let scheme = "avatar"
  static let page = URL(string: "avatar://stage/index.html")

  private static let types = [
    "index.html": "text/html", "stage.css": "text/css", "stage.js": "text/javascript",
  ]
  private let directory: URL
  private let addons: URL?
  private let pictures: URL?
  let camera: LiveCamera

  /// The add-ons that come with a stage.
  static func bundledAddons(of stage: URL) -> URL { stage.appending(path: "addons") }

  init(directory: URL, addons: URL?, pictures: URL?, camera: URL? = nil) {
    self.camera = LiveCamera(socket: camera)
    self.directory = directory
    self.addons = addons
    self.pictures = pictures
  }

  func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
    if task.request.url?.path == "/live" { return camera.start(task) }
    guard let url = task.request.url, let (data, type) = content(of: url),
      let response = HTTPURLResponse(
        url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": type])
    else { return task.didFailWithError(URLError(.fileDoesNotExist)) }
    task.didReceive(response)
    task.didReceive(data)
    task.didFinish()
  }

  func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) { camera.stop(task) }

  /// A QR code is drawn on demand, everything else is a file.
  func content(of url: URL) -> (data: Data, type: String)? {
    if url.path == "/qr" {
      let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
      return query?.first?.value.flatMap(QRCode.png).map { ($0, "image/png") }
    }
    guard let (file, type) = resolve(url.path) else { return nil }
    return (try? Data(contentsOf: file)).map { ($0, type) }
  }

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
    guard parts.count > 3, parts[0] == "addons", let type = AddonFolder.served[kind],
      let addons = AddonManifest.bundled.contains(parts[1])
        ? Self.bundledAddons(of: directory) : addons
    else { return nil }
    let file = ([parts[1]] + parts.dropFirst(3)).joined(separator: "/")
    return (addons.appending(path: file), type)
  }
}
