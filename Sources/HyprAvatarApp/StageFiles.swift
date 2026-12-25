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
  /// The pictures for the live figure.
  let camera: LiveCamera
  /// The movements of the person whom the figure mirrors.
  let face: LiveCamera

  /// The add-ons that come with a stage.
  static func bundledAddons(of stage: URL) -> URL { stage.appending(path: "addons") }

  /// The folder with the sockets of BetterCam is missing where nobody should be seen, for example in a film.
  init(directory: URL, addons: URL?, pictures: URL?, betterCam: URL? = nil) {
    camera = LiveCamera(socket: betterCam?.appending(path: "stage.sock"))
    face = LiveCamera(socket: betterCam?.appending(path: "face.sock"))
    self.directory = directory
    self.addons = addons
    self.pictures = pictures
  }

  func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
    if let feed = feed(for: task) { return feed.start(task) }
    guard let url = task.request.url, let (data, type) = content(of: url),
      let response = HTTPURLResponse(
        url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": type])
    else { return task.didFailWithError(URLError(.fileDoesNotExist)) }
    task.didReceive(response)
    task.didReceive(data)
    task.didFinish()
  }

  func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {
    feed(for: task)?.stop(task)
  }

  private func feed(for task: any WKURLSchemeTask) -> LiveCamera? {
    switch task.request.url?.path {
    case "/live": camera
    case "/face": face
    default: nil
    }
  }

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
