import Foundation
import HyprIPC

package struct ContextRules {
  let file: URL
  package private(set) var modes: [String: FieldContext] = [:]
  package private(set) var invalid = false

  static func valid(_ bundle: String) -> Bool {
    bundle.wholeMatch(of: /[a-zA-Z0-9._-]{1,256}/) != nil
  }

  mutating func reload() {
    do {
      let saved = try VoiceRulesFile(file: file).read(
        default: [String: FieldContext](), fieldCount: \.count)
      guard saved.keys.allSatisfy(Self.valid) else { throw CocoaError(.fileReadCorruptFile) }
      modes = saved
      invalid = false
    } catch {
      invalid = true
    }
  }

  package mutating func set(_ mode: FieldContext?, for bundle: String) throws {
    guard Self.valid(bundle) else { throw CommandError("Expected one app bundle ID") }
    let previous = modes
    reload()
    guard !invalid, previous == modes else { throw CocoaError(.fileReadCorruptFile) }
    var next = modes
    next[bundle] = mode
    try VoiceRulesFile(file: file).write(next)
    modes = next
  }
}

package struct ContextChange: Sendable {
  let id = UUID()
  let bundle: String
  let mode: FieldContext?
  let previous: FieldContext?

  func effective(in settings: VoiceSettings) -> FieldContext {
    mode ?? settings.profile(for: bundle).context
  }
}

extension VoiceSetup {
  func saveContext(_ change: ContextChange) -> Bool {
    do {
      guard contexts.modes[change.bundle] == change.previous else {
        throw CocoaError(.fileReadCorruptFile)
      }
      try contexts.set(change.mode, for: change.bundle)
      contextSaveFailed = false
      return true
    } catch {
      contextSaveFailed = true
      return false
    }
  }
}
