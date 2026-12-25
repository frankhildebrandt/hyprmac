import Foundation
import HyprDictation
import HyprIPC
import Observation

@MainActor @Observable package final class VoiceState {
  package var dictation = Dictation()
  package var pending: String?
  package var failure: VoiceFailure?
  package var confirmation: VoiceCommand?
  package internal(set) var modes: [VoiceMode] = []
  package internal(set) var mode: VoiceMode?
  package var canChangeMode: Bool { dictation.phase == .listening && !modes.isEmpty }
  package var usingChatGPT: Bool { mode?.engine == .chatgpt }
  package internal(set) var awaited: ActivationPhrase?
  package internal(set) var target: Target?
  package internal(set) var trace = VoiceTrace()
  package internal(set) var profile: VoiceProfile?
  var started = Date()
  var stopped: Date?

  package func recordingTime(at date: Date) -> String {
    let seconds = max(0, min(Recording.seconds, Int((stopped ?? date).timeIntervalSince(started))))
    return String(format: "%02d:%02d", seconds / 60, seconds % 60)
  }

  var missingPreview = false
  package enum Overlay { case hidden, meter, meterAndTranscript, notice }
  package var overlay: Overlay {
    if confirmation != nil || pending != nil || failure != nil { return .notice }
    guard dictation.phase != .idle else { return .hidden }
    return dictation.preview.contains { !$0.isWhitespace } ? .meterAndTranscript : .meter
  }
  package var visible: Bool { overlay != .hidden }

  package var action: VoiceCommand? {
    if let confirmation { return confirmation }
    if pending != nil { return .copy }
    if let failure {
      switch failure {
      case .accessibility, .microphone, .missingModel, .speechUnavailable, .key: return .settings
      default: return nil
      }
    }
    return dictation.phase == .listening ? .stop : nil
  }

  /// A text that missed its field appears where the user is working now.
  package func overlayTarget(frontmost: pid_t?) -> Target? {
    pending != nil && frontmost != target?.focus.pid ? nil : target
  }

  package var words: String { pending ?? dictation.preview }
}
