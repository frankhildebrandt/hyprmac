import Foundation
import HyprAvatarControl
import HyprIPC

@testable import HyprAvatarApp

/// The sources of the stage hold the same add-ons as the app.
let stageSources = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../AvatarStage").standardized

/// The least that describes an add-on. More fields begin with a comma.
func addonManifest(_ id: String, _ kind: String = "prop", _ more: String = "") -> String {
  #"{"format":1,"id":"\#(id)","name":"\#(id)","kind":"\#(kind)","main":"main.js","prompt":"A \#(id)"\#(more)}"#
}

/// Run an app that finds a file with this content in its work folder.
@MainActor func withFile(
  _ name: String, _ content: Data, _ work: (RuntimeFixture, _ file: String) throws -> Void
) throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let file = fixture.environment.root.appending(path: "work/" + name)
  try FileManager.default.createDirectory(
    at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
  try content.write(to: file)
  try work(fixture, file.path)
}

/// The camera of a test. It draws nothing.
@MainActor final class Shoot {
  let talk: FilmTalk
  let progress: (Double) -> Void
  private var result: Result<Void, any Error>?

  init(talk: FilmTalk, progress: @escaping (Double) -> Void) {
    (self.talk, self.progress) = (talk, progress)
  }

  func end(_ error: (any Error)?) { result = error.map(Result.failure) ?? .success(()) }

  func wait() async throws {
    while result == nil { try await Task.sleep(for: .milliseconds(5)) }
    try result?.get()
  }
}

/// Uses a private test session. No window opens and no global shortcut is registered.
@MainActor final class RuntimeFixture {
  let environment: AvatarEnvironment
  var shown: [StageState] = []
  var actions: [AvatarCommand] = []
  /// Questions about new add-ons that nobody has answered yet.
  var questions: [(manifests: [AddonManifest], answer: @MainActor (Bool) -> Void)] = []
  /// What the figure said aloud. A missing one stops the sound.
  var sounds: [Data?] = []
  /// Films that are being made. Each one waits for the test to end it.
  var shoots: [Shoot] = []
  private let google: FakeGoogle
  private let sound: FakeSound
  private let eleven: FakeEleven
  private let listen: VoiceDesk.Listener
  private let limit: Int
  private let tools: TakeTools
  let github: FakeService
  private(set) lazy var runtime = launch()

  private func launch() -> AvatarRuntime {
    let (google, github, sound, eleven) = (google, github, sound, eleven)
    return AvatarRuntime(
      environment: environment, stage: stageSources,
      voice: VoiceDesk(
        limit: limit,
        send: { $0.url?.host() == FakeEleven.host ? eleven.send($0) : try google.send($0) },
        sound: { try sound.call($0, $1) }, listen: listen),
      ownVoices: OwnVoices(file: environment.ownVoices, sound: { try sound.call($0, $1) }),
      service: { try github.ask($1) },
      play: { [weak self] in self?.sounds.append($0) }, register: { _ in },
      present: { [weak self] in self?.shown.append($0) },
      perform: { [weak self] in self?.actions.append($0) }, activity: { ["stage": "ready"] },
      confirm: { [weak self] in self?.questions.append(($0, $1)) }, picture: { Data("png".utf8) },
      shoot: { [weak self] talk, _, file, progress in
        try Data("film".utf8).write(to: file)
        let shoot = Shoot(talk: talk, progress: progress)
        self?.shoots.append(shoot)
        try await shoot.wait()
      }, takeTools: tools)
  }

  /// Quit and launch a new app on the same files. The caller starts it.
  func restart() {
    runtime.stop()
    runtime = launch()
  }

  init(
    config: String? = nil, google: FakeGoogle = FakeGoogle(), sound: FakeSound = FakeSound(),
    eleven: FakeEleven = FakeEleven(),
    limit: Int = 256 << 20,
    github: FakeService = FakeService(),
    listen: @escaping VoiceDesk.Listener = { _, _ in [] },
    mask: @escaping PersonMask = { _ in nil },
    hear: @escaping TakeTools.Listener = { _, _ in [] }
  ) throws {
    (self.google, self.sound, self.eleven, self.github) = (google, sound, eleven, github)
    (self.limit, self.listen) = (limit, listen)
    tools = TakeTools(mask: mask, hear: hear)
    environment = try AvatarEnvironment(sessionID: UUID().uuidString)
    if let config { try write(config) }
  }

  func write(_ config: String) throws {
    try FileManager.default.createDirectory(
      at: environment.root, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    try config.write(to: environment.config, atomically: true, encoding: .utf8)
  }

  /// Ask through the socket like a client, which gives up after five seconds. So first let the tests go on that
  /// already wait for the main thread.
  func call(_ method: String, _ params: Message = [:]) async throws -> Message {
    await Task.yield()
    let line = try Wire.encode(["jsonrpc": "2.0", "id": 1, "method": method, "params": params])
    let reply = try await Endpoint.avatar.exchange(line, session: environment.session)
    return try Wire.decode(reply)
  }

  /// Write an add-on into a folder outside the installed ones and return its path.
  func addon(_ id: String, _ kind: String = "prop", files: [String: String] = [:]) throws -> String
  {
    let folder = environment.root.appending(path: "work/" + id)
    try? FileManager.default.removeItem(at: folder)
    let content = [
      "addon.json": addonManifest(id, kind), "main.js": "export default () => ({})",
    ]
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
    try install(from: addon(id, kind))
  }

  func install(from folder: String) throws {
    try runtime.execute(["avatar.addon.install", folder])
    if !questions.isEmpty { questions.removeFirst().answer(true) }
  }

  func installed() throws -> [String] {
    let list = try runtime.execute(["avatar.addon.list"])["addons"] as? [Message]
    return (list ?? []).compactMap { $0["addon"] as? String }.filter {
      !AddonManifest.bundled.contains($0)
    }
  }

  func close() {
    runtime.stop()
    try? FileManager.default.removeItem(at: environment.root)
  }
}
