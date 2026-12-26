import Darwin
import Foundation
import HyprIPC
import WebKit

/// Gives the stage to BetterCam as the picture of its virtual camera. BetterCam listens only while somebody wants to
/// see the stage, so a connection is also the order to draw for it.
@MainActor final class CameraOutput: NSObject, WKScriptMessageHandlerWithReply {
  static let name = "output"
  enum Phase: String { case waiting, running }

  /// BetterCam appears without notice, and looking for its socket costs nearly nothing.
  private static let pause = Duration.milliseconds(500)
  /// BetterCam shows it in Full HD at most twice as fast as a usual camera.
  private static let paces = 15...60
  private static let size = (width: 1920, height: 1080)
  private static let bitrate = 16_000_000

  /// Called with the format of the picture before the first one and without one after the last.
  var ordered: (Message?) -> Void = { _ in }
  /// Called for every picture. WebKit slows down the timers of a stage that nobody sees, so the pace comes from here.
  var due: () -> Void = {}
  /// Missing without a stage that somebody could show.
  var phase: Phase? { search == nil ? nil : connection == nil ? .waiting : .running }

  private let socket: URL?
  private var search: Task<Void, Never>?
  private var connection: OutputConnection?
  private var clock: (any DispatchSourceTimer)?

  /// Without a socket nobody gets the stage, for example that of a film.
  init(socket: URL?) { self.socket = socket }

  /// The page draws and its window is open, or not any more.
  func offer(_ isReady: Bool) {
    guard let socket, isReady != (search != nil) else { return }
    guard isReady else {
      search?.cancel()
      search = nil
      return end()
    }
    search = Task { [weak self] in
      while !Task.isCancelled {
        if self?.connection == nil, let next = await OutputConnection.open(socket.path) {
          guard !Task.isCancelled, let self else { return next.close() }
          self.begin(next)
        }
        try? await Task.sleep(for: Self.pause)
      }
    }
  }

  private func begin(_ next: OutputConnection) {
    connection = next
    next.follow(
      ordered: { [weak self, weak next] pace in
        guard let self, let next, self.connection === next else { return }
        self.draw(pace: min(max(pace, Self.paces.lowerBound), Self.paces.upperBound))
      },
      ended: { [weak self, weak next] in
        guard let self, let next, self.connection === next else { return }
        self.end()
      })
  }

  private func draw(pace: Int) {
    ordered([
      "width": Self.size.width, "height": Self.size.height, "bitrate": Self.bitrate, "fps": pace,
    ])
    clock?.cancel()
    let clock = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
    clock.schedule(deadline: .now(), repeating: 1 / Double(pace), leeway: .milliseconds(1))
    clock.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.due() } }
    clock.activate()
    self.clock = clock
  }

  /// The page has lost its encoder. A new connection begins with a picture that stands for itself.
  func end() {
    guard let connection else { return }
    self.connection = nil
    clock?.cancel()
    clock = nil
    connection.close()
    ordered(nil)
  }

  /// A packet of the page. The answer lets it draw the next picture.
  func userContentController(
    _ controller: WKUserContentController, didReceive message: WKScriptMessage
  ) async -> (Any?, String?) {
    guard let connection else { return (nil, "BetterCam has gone") }
    if let fault = (message.body as? Message)?["fault"] {
      NSLog("The stage no longer draws for BetterCam: %@", String(describing: fault))
      end()
      return (true, nil)
    }
    guard let body = message.body as? Message, let isKey = body["isKey"] as? Bool,
      let picture = (body["data"] as? String).flatMap({ Data(base64Encoded: $0) })
    else { return (nil, "The stage sent a damaged picture") }
    var packet = Data()
    if let setup = (body["setup"] as? String).flatMap({ Data(base64Encoded: $0) }) {
      packet += OutputPacket.setup.encoded(setup)
    }
    packet += (isKey ? OutputPacket.key : .delta).encoded(picture)
    return await connection.send(packet) ? (true, nil) : (nil, "BetterCam has gone")
  }
}

/// The format of the live pictures from BetterCam, in the other direction: the length of the payload in network byte
/// order, a kind of one byte and the payload.
enum OutputPacket: UInt8 {
  case delta, key, setup

  func encoded(_ payload: Data) -> Data {
    withUnsafeBytes(of: UInt32(payload.count).bigEndian) { Data($0) } + [rawValue] + payload
  }
}
