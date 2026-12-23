import Foundation
import HyprAvatarControl
import HyprIPC

@testable import HyprAvatarApp

/// Uses a private test session. No window opens and no global shortcut is registered.
@MainActor final class RuntimeFixture {
  let environment: AvatarEnvironment
  var shown: [StageState] = []
  var actions: [AvatarCommand] = []
  /// Questions about new add-ons that nobody has answered yet.
  var questions: [(manifests: [AddonManifest], answer: @MainActor (Bool) -> Void)] = []
  /// What the figure said aloud. A missing one stops the sound.
  var sounds: [Data?] = []
  private let google: FakeGoogle
  private let listen: VoiceDesk.Listener
  private(set) lazy var runtime = launch()

  private func launch() -> AvatarRuntime {
    let google = google
    return AvatarRuntime(
      environment: environment, voice: VoiceDesk(send: { try google.send($0) }, listen: listen),
      play: { [weak self] in self?.sounds.append($0) }, register: { _ in },
      present: { [weak self] in self?.shown.append($0) },
      perform: { [weak self] in self?.actions.append($0) }, activity: { ["stage": "ready"] },
      confirm: { [weak self] in self?.questions.append(($0, $1)) }, picture: { Data("png".utf8) })
  }

  /// Quit and launch a new app on the same files. The caller starts it.
  func restart() {
    runtime.stop()
    runtime = launch()
  }

  init(
    config: String? = nil, google: FakeGoogle = FakeGoogle(),
    listen: @escaping VoiceDesk.Listener = { _, _ in [] }
  ) throws {
    (self.google, self.listen) = (google, listen)
    environment = try AvatarEnvironment(sessionID: UUID().uuidString)
    if let config { try write(config) }
  }

  func write(_ config: String) throws {
    try FileManager.default.createDirectory(
      at: environment.root, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    try config.write(to: environment.config, atomically: true, encoding: .utf8)
  }

  func call(_ method: String, _ params: Message = [:]) async throws -> Message {
    let line = try Wire.encode(["jsonrpc": "2.0", "id": 1, "method": method, "params": params])
    let reply = try await Endpoint.avatar.exchange(line, session: environment.session)
    return try Wire.decode(reply)
  }

  /// Write an add-on into a folder outside the installed ones and return its path.
  func addon(_ id: String, _ kind: String = "prop", files: [String: String] = [:]) throws -> String
  {
    let folder = environment.root.appending(path: "work/" + id)
    try? FileManager.default.removeItem(at: folder)
    let manifest =
      #"{"format":1,"id":"\#(id)","name":"\#(id)","kind":"\#(kind)","main":"main.js","prompt":"A \#(id)"}"#
    let content = ["addon.json": manifest, "main.js": "export default () => ({})"]
    for (name, text) in content.merging(files, uniquingKeysWith: { $1 }) where !text.isEmpty {
      let file = folder.appending(path: name)
      try FileManager.default.createDirectory(
        at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try text.write(to: file, atomically: true, encoding: .utf8)
    }
    return folder.path
  }

  /// Install an add-on and let the user agree.
  func install(_ id: String, _ kind: String = "prop") throws {
    try runtime.execute(["avatar.addon.install", addon(id, kind)])
    if !questions.isEmpty { questions.removeFirst().answer(true) }
  }

  func installed() throws -> [String] {
    let list = try runtime.execute(["avatar.addon.list"])["addons"] as? [Message]
    return (list ?? []).compactMap { $0["addon"] as? String }
  }

  func close() {
    runtime.stop()
    try? FileManager.default.removeItem(at: environment.root)
  }
}
