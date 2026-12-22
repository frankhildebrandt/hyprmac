import Foundation
import HyprDictation
import HyprIPC
import Observation

@MainActor @Observable package final class VoiceState {
  package var dictation = Dictation()
  package var pending: String?
  package var failure: VoiceFailure?
  package var confirmation: VoiceCommand?
  package internal(set) var usingChatGPT = false
  package internal(set) var target: Target?
  var level = 0.0
  package internal(set) var profile: VoiceProfile?
  var started = Date()
  var missingPreview = false
  package var visible: Bool {
    dictation.phase != .idle || confirmation != nil || pending != nil || failure != nil
  }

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

  package var words: String { pending ?? dictation.preview }
}
