import ApplicationServices
import Foundation
import HyprIPC

/// The AX elements and selection stay with the process that owns the permission.
package struct FieldTicket: Codable, Sendable {
  package let id: UUID
  let pid: pid_t
  let name: String
  package let bundle: String
  let anchor: CGRect?
  let windowBounds: CGRect?
  let supportsPrecedingText: Bool?

  @MainActor package var target: Target {
    let identity = Focus(pid: pid, window: nil, field: nil, selection: nil, secure: false)
    return Target(
      name: name, bundle: bundle, focus: identity, anchor: anchor, ticket: id,
      windowBounds: windowBounds)
  }
}

@MainActor package final class DictationAccess {
  static let ticketLifetime: Duration = .seconds(420)
  package let teams = TeamsFocus()
  package var current: () -> Target? = { Target.current() }
  package var trusted: () -> Bool = { AXIsProcessTrusted() }
  package var reachable: (Target) -> Bool = { $0.isReachable }
  package var insert: (Target, String) async -> Bool = { await $0.insert($1) }
  private var active: (id: UUID, field: Target, until: ContinuousClock.Instant)?
  private var contextCancelled = false

  package init() {}

  package func capture(diagnostics: FieldDiagnostics? = nil) async -> FieldTicket? {
    discard()
    contextCancelled = false
    guard trusted() else {
      diagnostics?.lostAccess()
      return nil
    }
    guard let first = current(), first.bundle != VoicePeer.voice.rawValue else {
      return nil
    }
    let candidate =
      first.identified
      ? first
      : await teams.recover(first) {
        trusted() ? current() : nil
      }
    guard let candidate else {
      diagnostics?.observe(first)
      return nil
    }
    let field = diagnostics?.track(candidate) ?? candidate
    let id = UUID()
    active = (id, field, .now + (first.identified ? Self.ticketLifetime : teams.lifetime))
    return FieldTicket(
      id: id, pid: field.focus.pid, name: field.name, bundle: field.bundle, anchor: field.anchor,
      windowBounds: field.windowBounds, supportsPrecedingText: true)
  }

  func diagnostics(for id: UUID, bundle: String? = nil) -> FieldDiagnostics? {
    guard let active, active.id == id, bundle == nil || bundle == active.field.bundle else {
      return nil
    }
    return active.field.diagnostics
  }

  /// The ticket stays valid while its field exists, no matter which window has the focus.
  package func matches(_ id: UUID) -> Bool {
    guard let active, active.id == id else { return false }
    guard .now < active.until else {
      active.field.diagnostics?.report.issue = .expired
      return false
    }
    guard trusted() else {
      active.field.diagnostics?.lostAccess()
      return false
    }
    return active.field.remainsAvailable(focused: current(), reachable: reachable)
  }

  func precedingText(_ id: UUID, bundle: String) -> String? {
    guard let active, active.id == id, active.field.bundle == bundle else { return nil }
    func authorized() -> Bool {
      self.active?.id == id && !contextCancelled && .now < active.until && trusted()
    }
    let reader = active.field.reader
    return reader.read(active.field, current: reader.current, while: authorized)
  }

  /// Cancellation can arrive before a delayed editor has produced its ticket.
  func cancelContext() { contextCancelled = true }

  package func deliver(_ text: String, id: UUID) async -> Bool {
    guard let field = active?.field, active?.id == id else { return false }
    let same = matches(id)
    active = nil
    let request = teams.request
    defer { if teams.request == request { teams.finish() } }
    guard same, !Task.isCancelled, !text.isEmpty,
      text.utf8.count <= DictationText.byteLimit, DictationText.isPlain(text)
    else { return false }
    return await insert(field, text)
  }

  package func discard() {
    active = nil
    teams.finish()
  }
}
