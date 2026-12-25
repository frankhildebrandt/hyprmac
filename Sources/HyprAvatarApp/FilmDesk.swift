import Foundation
import HyprAvatarControl
import HyprIPC

/// Draws a talk into a new file, without a format as the pages of a PDF, and tells from 0 to 1 how far it is. A cancelled task ends with an error.
typealias FilmShoot =
  @MainActor (
    _ talk: FilmTalk, _ format: FilmFormat?, _ file: URL, _ progress: @escaping (Double) -> Void
  ) async throws -> Void

/// Makes one film or PDF at a time. Until it is complete, it lies hidden beside its place.
@MainActor final class FilmDesk {
  private struct Job {
    enum Phase: String { case running, done, failed, cancelled }
    /// Missing as soon as nobody films it any more, because its recordings can be large.
    private(set) var talk: FilmTalk?
    let file: URL
    private(set) var phase = Phase.running
    var progress = 0.0
    private(set) var error: String?

    init(_ talk: FilmTalk, _ file: URL) { (self.talk, self.file) = (talk, file) }

    mutating func end(_ phase: Phase, _ error: String? = nil) {
      (self.phase, self.error, talk) = (phase, error, nil)
      if phase == .done { progress = 1 }
    }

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
  var slides: Set<String> { isRunning ? Set(job?.talk?.deck.pictures ?? []) : [] }
  var photos: Set<String> { isRunning ? job?.talk?.stage.photos ?? [] : [] }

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
    let (last, hadKey) = (task, talk.voice.outlook(for: talk.words).hasKey)
    job = Job(talk, file)
    task = Task {
      await last?.value
      await make(talk, plan, hadKey: hadKey)
    }
  }

  func cancel() throws {
    guard isRunning else { throw CommandError("HyprAvatar is not exporting a talk") }
    job?.talk?.voice.stop()
    job?.end(.cancelled)
    task?.cancel()
  }

  /// The app quits, so nobody waits for the task.
  func stop() {
    guard isRunning, let job else { return }
    try? cancel()
    try? FileManager.default.removeItem(at: job.draft)
  }

  private func make(_ talk: FilmTalk, _ plan: FilmPlan, hadKey: Bool) async {
    guard let job else { return }
    let activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiated, reason: "Exporting a talk")
    defer { ProcessInfo.processInfo.endActivity(activity) }
    var error: String?
    do {
      try Task.checkCancellation()
      try? FileManager.default.removeItem(at: job.draft)
      if plan.format != nil { try await talk.waitForVoice(hadKey: hadKey) }
      try await shoot(talk, plan.format, job.draft) { [weak self] in self?.job?.progress = $0 }
      try Task.checkCancellation()
      try publish(job, replace: plan.replace)
    } catch let failure { error = failure.localizedDescription }
    try? FileManager.default.removeItem(at: job.draft)
    guard isRunning, !Task.isCancelled else { return }
    self.job?.end(error == nil ? .done : .failed, error)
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
  /// Wait for the keys, for every sentence and for the times of its words, however long that takes. If the voice of a
  /// figure fails, a part of the film would be silent. The same happens without its key or if somebody removes one.
  func waitForVoice(hadKey: Bool = false) async throws {
    defer { voice.stop() }
    while voice.outlook(for: words).awaitsKey { try await Task.sleep(for: .milliseconds(200)) }
    let outlook = voice.outlook(for: words)
    guard hadKey || outlook.hasKey || outlook.failure != nil else { return }
    while voice.lacks(words) {
      try Task.checkCancellation()
      let outlook = voice.outlook(for: words)
      if let failure = outlook.failure { throw CommandError(failure) }
      if let silent = outlook.withoutKey {
        throw CommandError("There is no key for the voice \(silent.speaker) of the talk")
      }
      voice.fetch(words)
      try await Task.sleep(for: .milliseconds(200))
    }
    voice.fetch(words)
    while voice.isListening(to: words) { try await Task.sleep(for: .milliseconds(200)) }
  }
}
