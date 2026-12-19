import Foundation

/// Never perform filesystem traversal on the PTY, UI or cooperative executor.
public actor BackgroundResolver {
  private nonisolated let queue = DispatchSerialQueue(label: "HyprTerm.projects", qos: .utility)
  public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

  private let settings: WindowSettings
  private var choices: [[String]: WindowSettings.BackgroundShader] = [:]
  private var remaining: [WindowSettings.BackgroundShader] = []
  public init(settings: WindowSettings) { self.settings = settings }

  public func background(in directory: URL?) -> BackgroundStyle {
    settings.background(in: directory) { scope in
      if let choice = choices[scope] { return choice }
      if remaining.isEmpty {
        remaining = WindowSettings.BackgroundShader.allCases.filter(\.isEffect).shuffled()
      }
      let choice = remaining.removeLast()
      choices[scope] = choice
      return choice
    }
  }
}
