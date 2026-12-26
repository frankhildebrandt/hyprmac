import Foundation
import HyprDictation

/// Start before target acquisition, even if the microphone never opens.
@MainActor final class VoiceAttempt {
  let field = FieldDiagnostics()
  private let access: VoiceReport.Access
  private let startedAt = Date()
  private let start = ContinuousClock.now
  private var processing: ContinuousClock.Instant?
  private var insertion: ContinuousClock.Instant?
  private var stage = VoiceReport.Stage.capture

  init(linked: Bool) { access = linked ? .hyprMac : .local }

  func recording() { stage = .recording }

  func released() {
    stage = .processing
    processing = .now
  }

  func inserting() {
    stage = .insertion
    insertion = .now
  }

  func report(_ outcome: VoiceReport.Outcome, failure: VoiceFailure?) -> VoiceReport {
    let end = ContinuousClock.now
    func milliseconds(from: ContinuousClock.Instant, to: ContinuousClock.Instant) -> Int {
      let parts = from.duration(to: to).components
      return Int(parts.seconds * 1000 + parts.attoseconds / 1_000_000_000_000_000)
    }
    return VoiceReport(
      startedAt: startedAt, access: access, stage: stage, outcome: outcome, failure: failure,
      field: field.report, durationMs: milliseconds(from: start, to: end),
      processingMs: processing.map { milliseconds(from: $0, to: insertion ?? end) },
      insertionMs: insertion.map { milliseconds(from: $0, to: end) })
  }
}
