import Darwin
import Foundation
import HyprIPC
import Security
import WebKit

/// Passes on to the page what BetterCam makes of the camera: the pictures for the live figure or the movements of a face.
/// BetterCam turns the camera on for as long as this connection lasts, so it only exists while a stage that somebody can
/// see needs it.
@MainActor final class LiveCamera {
  enum Phase: String { case waiting, running }

  /// Attempts of the page, one each second, before somebody has to look for the reason.
  private static let patience = 3
  /// The live figure still leaves the stage in its beam of light.
  private static let farewell = Duration.seconds(3)

  /// Missing while nobody wants to see the camera.
  private(set) var phase: Phase?
  /// Tells whether anything arrives. BetterCam gets some time before the answer is no.
  var changed: (_ isThere: Bool) -> Void = { _ in }
  private let socket: URL?
  private var isWanted = false
  private var attempts = 0
  private var reader: (task: any WKURLSchemeTask, source: any DispatchSourceRead)?
  /// The page has asked for the camera and the socket is not open yet.
  private var opening: (any WKURLSchemeTask)?

  /// Without a socket there is no camera, for example on the stage of a film.
  init(socket: URL?) { self.socket = socket }

  /// The scene has changed, or the window was opened or closed.
  func want(_ isWanted: Bool) {
    guard isWanted != self.isWanted else { return }
    self.isWanted = isWanted
    (attempts, phase) = (0, isWanted ? .waiting : nil)
    guard !isWanted else { return }
    Task {
      try? await Task.sleep(for: Self.farewell)
      if !self.isWanted { hangUp() }
    }
  }

  /// The page asks for the camera. It comes back a second after every failure.
  func start(_ task: any WKURLSchemeTask) {
    guard isWanted, let socket else { return refuse(task) }
    opening = task
    Task {
      let descriptor = await Self.connect(socket.path)
      guard let opening, opening === task else {
        descriptor.map { _ = close($0) }
        return
      }
      self.opening = nil
      guard isWanted, let descriptor else {
        refuse(task)
        return missed()
      }
      follow(descriptor, for: task)
    }
  }

  /// The page no longer listens.
  func stop(_ task: any WKURLSchemeTask) {
    if opening === task { opening = nil }
    guard let reader, reader.task === task else { return }
    self.reader = nil
    reader.source.cancel()
  }

  /// macOS may ask the user before it opens the socket, which must not hold up the stage.
  private nonisolated static func connect(_ path: String) async -> Int32? {
    await withCheckedContinuation { reply in
      DispatchQueue.global(qos: .userInitiated).async {
        reply.resume(returning: try? LocalSocket.open(path, listening: false))
      }
    }
  }

  private func refuse(_ task: any WKURLSchemeTask) {
    task.didFailWithError(URLError(.resourceUnavailable))
  }

  private func missed() {
    guard isWanted else { return }
    phase = .waiting
    attempts += 1
    if attempts == Self.patience { changed(false) }
  }

  private func follow(_ descriptor: Int32, for task: any WKURLSchemeTask) {
    if let reader { finish(reader.task) }
    let type = ["Content-Type": "application/octet-stream"]
    if let url = task.request.url,
      let response = HTTPURLResponse(
        url: url, statusCode: 200, httpVersion: nil, headerFields: type)
    {
      task.didReceive(response)
    }
    let source = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: .main)
    source.setEventHandler { [weak self] in
      MainActor.assumeIsolated { self?.receive(descriptor, for: task) }
    }
    source.setCancelHandler { close(descriptor) }
    reader = (task, source)
    source.activate()
  }

  private func receive(_ descriptor: Int32, for task: any WKURLSchemeTask) {
    guard let reader, reader.task === task else { return }
    var data = Data(count: 1 << 18)
    let count = data.withUnsafeMutableBytes { read(descriptor, $0.baseAddress, $0.count) }
    if count < 0 && errno == EINTR { return }
    guard count > 0 else {
      finish(task)
      return missed()
    }
    task.didReceive(data.prefix(count))
    guard phase != .running, isWanted else { return }
    (attempts, phase) = (0, .running)
    changed(true)
  }

  private func finish(_ task: any WKURLSchemeTask) {
    stop(task)
    task.didFinish()
  }

  private func hangUp() { if let reader { finish(reader.task) } }
}

extension LiveCamera {
  /// BetterCam offers its sockets in the container that both apps share. Only a signed app belongs to it.
  static var betterCam: URL? {
    signingTeam.flatMap {
      FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: $0 + ".de.bettercam.camera")
    }
  }

  private static var signingTeam: String? {
    var code: SecCode?
    var signed: SecStaticCode?
    var info: CFDictionary?
    guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
      SecCodeCopyStaticCode(code, [], &signed) == errSecSuccess, let signed,
      SecCodeCopySigningInformation(signed, SecCSFlags(rawValue: kSecCSSigningInformation), &info)
        == errSecSuccess
    else { return nil }
    return (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
  }
}
