import AVFoundation
import AppKit
import HyprDictation
import HyprIPC

@MainActor package final class VoiceRuntime {
  package typealias Rewriter =
    @MainActor (String, @escaping @MainActor () async -> Bool) async throws -> String
  package var rewriter: (VoiceMode, VoiceProfile) -> Rewriter? = { _, _ in nil }
  package let state = VoiceState()
  package var diagnostics: VoiceDiagnostics?
  var attempt: VoiceAttempt?
  package var settings = VoiceSettings()
  package let playback = Playback()
  package let teams = TeamsFocus()
  package var link: VoiceLink?
  var opening: Task<Void, Never>?
  var heldDuringOpen = false
  var pause: SpeechPause?
  package var clock: () -> Double = { ProcessInfo.processInfo.systemUptime }
  package var limit: Duration = .seconds(Recording.seconds)
  package var transcriptionLimit: Duration = .seconds(100)
  package var trusted: () -> Bool = { AXIsProcessTrusted() }
  package var target: () -> Target? = { Target.current() }
  package var capture: (VoiceModel) throws -> (AsyncThrowingStream<Data, any Error>, () -> Void) = {
    model in
    guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
      throw VoiceFailure.microphone
    }
    let microphone = Microphone(model: model)
    return (microphone.start(), { microphone.stop() })
  }
  package var cloudKey: (VoiceKey) throws -> String = { try $0.load() }
  package var connectLive: @Sendable (URLRequest) -> any LiveConnection = { LiveSocket($0) }
  package var cloudSend: @Sendable (URLRequest) async throws -> (Data, Int) = TranscriptionRequest
    .send
  package var live: SpeechTake.Live = AppleSpeech.transcribe
  package var dictation: @Sendable ([String]) -> SpeechTake.Live = AppleSpeech.withHints
  package var reachable: (Target) -> Bool = { $0.isReachable }
  package var insert: (Target, String) async -> Bool = { await $0.insert($1) }
  package var copy: (String) -> Bool = { text in
    let board = NSPasteboard.general
    board.clearContents()
    return board.setString(text, forType: .string)
  }
  package var changed: () -> Void = {}
  var application: (VoiceCommand) throws -> Void = { _ in }
  package var propose: (([String]) throws -> Void)?
  package var hasProposal: () -> Bool = { false }

  private var stop: (() -> Void)?
  private var deadline: Task<Void, Never>?
  private var operation: Task<Void, Never>?
  private var current: SpeechTake?

  package init() {}

  var owner: UUID?

  package func hold(_ action: VoiceCommand) throws {
    if action == .start {
      guard state.dictation.phase == .idle, state.pending == nil else { return }
      try execute(.start, held: true)
    } else if action == .mode {
      if owner != nil, owner == state.dictation.id { try execute(.mode) }
    } else if heldDuringOpen, opening != nil {
      finishAttempt()
    } else if let owner, owner == state.dictation.id, state.dictation.phase == .listening {
      self.owner = nil
      try execute(action)
    }
  }

  func release() throws {
    guard let id = state.dictation.release() else { throw CommandError("No recording") }
    attempt?.released()
    state.stopped = Date()
    expire(id, after: transcriptionLimit, with: .timeout)
    stop?()
    stop = nil
  }

  func begin(_ app: Target) throws {
    let profile = settings.profile(for: app.bundle)
    let versions = profile.cloudEntries.isEmpty ? nil : settings.usageVersions
    state.target = app
    state.profile = profile
    var credential: String?
    if let provider = profile.model.audioProvider {
      guard app.identified else { throw VoiceFailure.noTarget }
      credential = try cloudKey(provider)
    } else if profile.model.appleSpeech == nil {
      _ = try settings.local.tool(for: profile.model)
    }
    let input = try DictationInput { [capture] in try capture(profile.model) }
    guard let id = state.dictation.begin() else {
      input.stop()
      return
    }
    attempt?.recording()
    let restore = playback.begin(profile)
    self.stop = {
      input.stop()
      restore?()
    }
    expire(id, after: limit, with: .tooLong)
    state.started = Date()
    state.stopped = nil
    state.missingPreview = false
    state.failure = nil
    let take = SpeechTake(
      profile: profile, live: stream(for: profile, credential: credential, app: app, id: id),
      partial: { [weak self] text in
        Task { @MainActor in
          guard let self, self.state.dictation.id == id else { return }
          let previous = self.state.overlay
          self.state.dictation.update(text, for: id)
          if previous != self.state.overlay { self.changed() }
        }
      },
      unavailable: { [weak self] failure in
        Task { @MainActor in
          guard let self, self.state.dictation.id == id else { return }
          if profile.model.streamsFinalText {
            self.fail(profile.model.appleSpeech == nil ? failure : .speechUnavailable)
          } else {
            self.state.missingPreview = true
          }
        }
      })
    current = take
    let rewriters = offerModes(of: profile, for: app)
    operation = Task { [weak self, models = settings.local, credential, cloudSend] in
      do {
        try await input.collect(into: take) { level in
          guard self?.state.dictation.id == id else { return }
          self?.record(level)
        }
        guard self?.state.dictation.id == id, self?.state.dictation.phase == .transcribing
        else { return }
        let text = try await take.finish(process: { raw in
          guard let self, self.state.dictation.id == id, let mode = self.state.mode,
            let rewrite = rewriters[mode.id]
          else { return raw }
          // Speech is complete. Each language model has its own timeout.
          self.deadline?.cancel()
          return await self.revise(raw, as: mode, with: rewrite, for: app, id: id)
        }) { [weak self] wave, profile in
          if let credential {
            guard let self else { throw VoiceFailure.noTarget }
            let (upload, context) = try await self.hints(for: profile, app: app, id: id)
            return try await CloudSpeech.transcribe(
              wave, for: upload, key: credential, context: context, send: cloudSend)
          }
          return try await models.transcribe(wave, for: profile)
        }
        try await self?.complete(text, for: app, id: id, versions: versions)
      } catch {
        guard self?.state.dictation.id == id else { return }
        self?.fail(error as? VoiceFailure ?? .recognizer)
      }
    }
  }

  /// Only streaming models read hints here, and only after the recording has started.
  private func stream(for profile: VoiceProfile, credential: String?, app: Target, id: UUID)
    -> SpeechTake.Live
  {
    if profile.model == .openaiLive, let credential {
      return LiveSpeech(
        key: credential,
        hints: { [weak self] in
          guard let self else { throw VoiceFailure.noTarget }
          let (current, text) = try await self.hints(for: profile, app: app, id: id)
          return (current.openAIKeywords, current.cloudContext(text))
        },
        connect: connectLive,
        valid: permission(for: app, id: id)
      ).transcribe
    }
    guard profile.model == .appleDictation else { return live }
    return { [weak self, dictation] audio, locale, publish in
      let text = try await self?.hints(for: profile, app: app, id: id).1
      let hints = profile.appleHints(before: text)
      try Task.checkCancellation()
      return try await dictation(hints)(audio, locale, publish)
    }
  }

  /// Recheck ownership after the desktop replies. The hold can end while IPC is in flight.
  func permission(for app: Target, id: UUID) -> @MainActor @Sendable () async -> Bool {
    { [weak self] in
      guard let self, self.state.dictation.id == id, !Task.isCancelled,
        await self.stillAvailable(app)
      else { return false }
      return self.state.dictation.id == id && !Task.isCancelled
    }
  }

  /// The field that started the dictation keeps it, even while another window has the focus.
  func stillAvailable(_ original: Target) async -> Bool {
    if let id = original.ticket {
      return await link?.matches(id, diagnostics: original.diagnostics) == true
    }
    guard trusted() else {
      original.diagnostics?.lostAccess()
      return false
    }
    return original.remainsAvailable(focused: target(), reachable: reachable)
  }

  private func complete(_ text: String, for app: Target, id: UUID, versions: [VoiceRuleVersion]?)
    async throws
  {
    guard state.dictation.id == id else { return }
    var finished = state.dictation
    var outcome = VoiceReport.Outcome.empty
    if let words = try finished.complete(text, for: id) {
      attempt?.inserting()
      let delivered: Bool
      if let ticket = app.ticket {
        delivered = await link?.deliver(words, to: ticket, diagnostics: app.diagnostics) == true
      } else {
        delivered = await stillAvailable(app) ? await insert(app, words) : false
      }
      guard state.dictation.id == id else { return }
      outcome = delivered ? .delivered : .copyOffered
      if delivered {
        deadline?.cancel()
        await recordUsage(words, for: app, versions: versions)
        guard state.dictation.id == id else { return }
      } else {
        state.pending = words
      }
    }
    clear(outcome)
    changed()
  }

  private func expire(_ id: UUID, after delay: Duration, with failure: VoiceFailure) {
    deadline?.cancel()
    deadline = Task { [weak self] in
      do { try await Task.sleep(for: delay) } catch { return }
      guard let self, self.state.dictation.id == id else { return }
      self.fail(failure)
    }
  }

  func fail(_ failure: VoiceFailure) {
    clear(.failed, failure: failure)
    state.failure = failure
    changed()
  }

  func clear(_ outcome: VoiceReport.Outcome = .cancelled, failure: VoiceFailure? = nil) {
    finishAttempt(outcome, failure: failure)
    deadline?.cancel()
    deadline = nil
    state.confirmation = nil
    stop?()
    stop = nil
    operation?.cancel()
    operation = nil
    current?.cancel()
    current = nil
    state.dictation.cancel()
    state.modes = []
    state.mode = nil
    owner = nil
    pause = nil
    state.trace = VoiceTrace()
  }
}
