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

  func report(_ error: any Error) { problem = error.localizedDescription }
}
