import Foundation
import HyprAvatarControl
import HyprIPC

/// Draws a talk into a new file, without a format as the pages of a PDF, and tells from 0 to 1 how far it is. A cancelled task ends with an error.
package typealias FilmShoot =
  @MainActor (
    _ talk: FilmTalk, _ format: FilmFormat?, _ file: URL, _ progress: @escaping (Double) -> Void
  ) async throws -> Void

/// Makes one film or PDF at a time. Until it is complete, it lies hidden beside its place.
@MainActor final class FilmDesk {
  private struct Job {
    enum Phase: String { case running, done, failed, cancelled }
    let talk: FilmTalk
    let file: URL
    var phase = Phase.running
    var progress = 0.0
    var error: String?

    var draft: URL {
      file.deletingLastPathComponent().appending(
        path: ".\(file.lastPathComponent).partial.\(file.pathExtension)")
    }
  }

  private let shoot: FilmShoot
  /// Called with the reason if there is no film. Nobody has to hear about a cancelled one.
  private let ended: (_ file: URL, _ error: String?) -> Void
  private var job: Job?
  private var task: Task<Void, Never>?

  init(shoot: @escaping FilmShoot, ended: @escaping (URL, String?) -> Void) {
    (self.shoot, self.ended) = (shoot, ended)
  }

  var isRunning: Bool { job?.phase == .running }

  /// The pictures that the film still needs, even if the live stage has already forgotten them.
  var slides: Set<String> { isRunning ? Set(job?.talk.deck.pictures ?? []) : [] }
  var photos: Set<String> { isRunning ? job?.talk.stage.photos ?? [] : [] }

  var status: Message? {
    guard let job else { return nil }
    var message: Message = [
      "state": job.phase.rawValue, "file": job.file.path,
      "progress": (job.progress * 100).rounded(.down) / 100,
    ]
    message["error"] = job.error
    return message
  }

  func start(_ talk: FilmTalk, _ plan: FilmPlan) throws {
    guard !isRunning else {
      throw CommandError("HyprAvatar is already exporting a talk. Stop it with avatar.film.cancel.")
    }
    let file = URL(filePath: plan.file)
    var isFolder: ObjCBool = false
    let folder = file.deletingLastPathComponent().path
    guard FileManager.default.fileExists(atPath: folder, isDirectory: &isFolder), isFolder.boolValue
    else { throw CommandError("There is no folder " + folder) }
    guard plan.replace || !FileManager.default.fileExists(atPath: file.path) else {
      throw CommandError("\(file.path) already exists. Choose another name or set replace.")
    }
    let last = task
    job = Job(talk: talk, file: file)
    task = Task {
      await last?.value
      await make(talk, plan)
    }
  }

  func cancel() throws {
    guard isRunning else { throw CommandError("HyprAvatar is not exporting a talk") }
    job?.phase = .cancelled
    task?.cancel()
  }

  /// The app quits, so nobody waits for the task.
  func stop() {
    guard isRunning, let job else { return }
    try? cancel()
    try? FileManager.default.removeItem(at: job.draft)
  }

  private func make(_ talk: FilmTalk, _ plan: FilmPlan) async {
    guard let job else { return }
    let activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiated, reason: "Exporting a talk")
    defer { ProcessInfo.processInfo.endActivity(activity) }
    var error: String?
    do {
      try Task.checkCancellation()
      try? FileManager.default.removeItem(at: job.draft)
      if plan.format != nil { try await talk.waitForVoice() }
      try await shoot(talk, plan.format, job.draft) { [weak self] in self?.job?.progress = $0 }
      try Task.checkCancellation()
      try publish(job, replace: plan.replace)
    } catch let failure { error = failure.localizedDescription }
    try? FileManager.default.removeItem(at: job.draft)
    guard isRunning, !Task.isCancelled else { return }
    self.job?.phase = error == nil ? .done : .failed
    self.job?.error = error
    if error == nil { self.job?.progress = 1 }
    ended(job.file, error)
  }

  /// Another file may have appeared in the meantime. Only an agreed one goes.
  private func publish(_ job: Job, replace: Bool) throws {
    if replace, FileManager.default.fileExists(atPath: job.file.path) {
      _ = try FileManager.default.replaceItemAt(job.file, withItemAt: job.draft)
    } else {
      try FileManager.default.moveItem(at: job.draft, to: job.file)
    }
  }
}

extension FilmTalk {
  /// Wait for the key, for every sentence and for the times of its words, however long that takes. If the voice fails,
  /// half of the film would be silent.
  func waitForVoice() async throws {
    defer { voice.stop() }
    guard !deck.words.isEmpty else { return }
    while voice.awaitsKey() { try await Task.sleep(for: .milliseconds(200)) }
    if !voice.hasKey, let failure = voice.failure { throw CommandError(failure) }
    while voice.lacks(deck.words) {
      voice.fetch(deck.words)
      try await Task.sleep(for: .milliseconds(200))
      if let failure = voice.failure { throw CommandError(failure) }
    }
    while voice.isListening(to: deck.words) { try await Task.sleep(for: .milliseconds(200)) }
  }
}
