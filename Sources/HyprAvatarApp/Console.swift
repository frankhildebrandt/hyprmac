import HyprAvatarControl
import Observation

/// What the director's console shows. Every click sends the same command as the command line.
@MainActor @Observable final class Console {
  typealias Run = ([String], _ failed: @escaping @MainActor (String) -> Void) -> Void

  /// Missing until the first scene is there.
  var stage: StageActions?
  /// Why the last command did not work.
  private(set) var problem: String?
  @ObservationIgnored private let run: Run

  init(run: @escaping Run) { self.run = run }

  func perform(_ action: StageAction) {
    if let command = action.command() { send(command) }
  }

  func send(_ args: [String]) {
    problem = nil
    run(args) { [weak self] in self?.problem = $0 }
  }

  /// Call a function with what the user has entered. A refused call keeps it, so that one value can be corrected.
  func call(_ function: StageFunction, _ changes: inout [String: AddonValue]) {
    do { send(try function.command(changes)) } catch { report(error) }
    if problem == nil { changes = [:] }
  }

  func report(_ error: any Error) { report(error.localizedDescription) }

  func report(_ reason: String) { problem = reason }
}
