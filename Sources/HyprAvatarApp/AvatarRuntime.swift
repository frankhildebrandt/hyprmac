import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

/// Owns the scene, the control socket and the configuration. It needs neither a window nor WebKit.
@MainActor package final class AvatarRuntime {
  private let environment: AvatarEnvironment
  private let register: ([String: [String]]) throws -> Void
  private let present: (StageState) -> Void
  private let perform: (AvatarCommand) -> Void
  private let activity: () -> Message
  private let watcher = ConfigWatch()
  private var server: LocalServer?
  private var state: StageState?
  private var configError: String?
  package private(set) var settings = AvatarSettings()

  package init(
    environment: AvatarEnvironment, register: @escaping ([String: [String]]) throws -> Void,
    present: @escaping (StageState) -> Void, perform: @escaping (AvatarCommand) -> Void,
    activity: @escaping () -> Message
  ) {
    self.environment = environment
    self.register = register
    self.present = present
    self.perform = perform
    self.activity = activity
  }

  package func start() throws {
    server = try LocalServer(directory: environment.root) { [weak self] line in
      DispatchQueue.main.sync {
        Wire.reply(line, commands: AvatarCommand.actions) { args in
          guard let self else { throw CommandError("HyprAvatar is stopping") }
          return try self.execute(args)
        }
      }
    }
    do { try load() } catch { configError = error.localizedDescription }
    try show(settings.start())
    try watcher.start(environment.config) { [weak self] in
      _ = try? self?.execute([AvatarCommand.reload.rawValue])
    }
  }

  package func stop() {
    watcher.stop()
    server?.stop()
    server = nil
  }

  @discardableResult
  package func execute(_ args: [String]) throws -> Message {
    guard var next = state else { throw CommandError("HyprAvatar is not ready") }
    let command = try AvatarCommand.validated(args)
    switch command {
    case .status: return try status(next)
    case .activate, .quit: perform(command)
    case .reload: try reload()
    case .resetScene: try show(settings.start())
    case .setScene, .light, .gesture, .move, .turn, .camera:
      try next.apply(args, lights: settings.lights)
      show(next)
    }
    return ["accepted": true]
  }

  private func show(_ next: StageState) {
    state = next
    present(next)
  }

  /// Keep the previous configuration unless every declaration and shortcut works.
  private func load() throws {
    let candidate = try AvatarSettings.read(environment.config)
    if environment.registerGlobalShortcuts { try register(candidate.shortcuts.global) }
    settings = candidate
    configError = nil
  }

  /// An edited light becomes visible at once if the stage is using it.
  private func reload() throws {
    let previous = settings.lights
    do { try load() } catch {
      configError = error.localizedDescription
      throw error
    }
    guard var next = state else { return }
    if let light = next.light, let room = try? settings.lights.room(light),
      room != (try? previous.room(light))
    {
      try next.apply([AvatarCommand.light.rawValue, light], lights: settings.lights)
    }
    show(next)
  }

  private func status(_ state: StageState) throws -> Message {
    var message = activity()
    message["scene"] = try state.message()
    message["lights"] = settings.lights.names
    message["configError"] = configError
    return message
  }
}
