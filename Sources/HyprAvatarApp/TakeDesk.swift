import Foundation
import HyprAvatarControl
import HyprIPC

/// Turns one recording at a time into a figure. Everything happens on this Mac.
@MainActor final class TakeDesk {
  private struct Job {
    enum Phase: String { case running, done, failed }
    let addon: String
    var phase = Phase.running
    var progress = 0.0
    var error: String?
  }

  private let addons: AddonDesk
  private let tools: TakeTools
  /// Called with the reason if there is no figure.
  private let ended: (_ name: String, _ error: String?) -> Void
  private var job: Job?
  private var task: Task<Void, Never>?

  init(
    addons: AddonDesk, tools: TakeTools, ended: @escaping (String, String?) -> Void
  ) {
    (self.addons, self.tools, self.ended) = (addons, tools, ended)
  }

  var status: Message? {
    guard let job else { return nil }
    var message: Message = [
      "state": job.phase.rawValue, "addon": job.addon,
      "progress": (job.progress * 100).rounded(.down) / 100,
    ]
    message["error"] = job.error
    return message
  }

  /// Answers with the ID of the figure that will be there soon. The person speaks this language.
  func start(_ plan: TakePlan, in language: String) throws -> String {
    guard job?.phase != .running else {
      throw CommandError("HyprAvatar is already preparing a recording. See avatar.status.")
    }
    guard MovieClip.isMovie(plan.file), FileManager.default.fileExists(atPath: plan.file) else {
      throw CommandError("There is no movie " + plan.file)
    }
    let id = plan.id(avoiding: addons.taken)
    try addons.checkRecording(id)
    job = Job(addon: id)
    task = Task { await make(plan, id, language) }
    return id
  }

  func stop() { task?.cancel() }

  private func make(_ plan: TakePlan, _ id: String, _ language: String) async {
    let activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiated, reason: "Preparing a recording")
    defer { ProcessInfo.processInfo.endActivity(activity) }
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    var error: String?
    do {
      try await TakeFolder(root: root, id: id, name: plan.name, language: language)
        .fill(from: URL(filePath: plan.file), tools) { job?.progress = $0 }
      try Task.checkCancellation()
      try addons.add(recording: root, id)
    } catch let failure { error = failure.localizedDescription }
    guard !Task.isCancelled else { return }
    if error == nil { job?.progress = 1 }
    job?.phase = error == nil ? .done : .failed
    job?.error = error
    ended(plan.name, error)
  }
}
