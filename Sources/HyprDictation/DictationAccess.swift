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
  private var focusProvider: (() -> Target?)?
  package var current: () -> Target? {
    get { focusProvider ?? { Target.current() } }
    set { focusProvider = newValue }
  }
  package var trusted: () -> Bool = { AXIsProcessTrusted() }
  package var insert: (Target, String) async -> Bool = { await $0.insert($1) }
  private var active: (id: UUID, field: Target, until: ContinuousClock.Instant)?
  private var contextCancelled = false

  package init() {}

  package func capture() async -> FieldTicket? {
    discard()
    contextCancelled = false
    guard trusted(), let first = current(), first.bundle != VoicePeer.voice.rawValue else {
      return nil
    }
    let candidate =
      first.identified
      ? first
      : await teams.recover(first) {
        trusted() ? current() : nil
      }
    guard let field = candidate else { return nil }
    let id = UUID()
    active = (id, field, .now + (first.identified ? Self.ticketLifetime : teams.lifetime))
    return FieldTicket(
      id: id, pid: field.focus.pid, name: field.name, bundle: field.bundle, anchor: field.anchor,
      windowBounds: field.windowBounds, supportsPrecedingText: true)
  }

  package func matches(_ id: UUID) -> Bool {
    guard let active, active.id == id, .now < active.until, trusted(), let now = current(),
      now.bundle == active.field.bundle
    else { return false }
    return active.field.focus.matches(now.focus)
  }

  func precedingText(_ id: UUID, bundle: String) -> String? {
    guard let active, active.id == id, active.field.bundle == bundle else { return nil }
    func authorized() -> Bool {
      self.active?.id == id && !contextCancelled && .now < active.until && trusted()
    }
    let reader = active.field.reader
    return reader.read(
      active.field, current: { (focusProvider ?? reader.current)() }, while: authorized)
  }

  /// Cancellation can arrive before a delayed editor has produced its ticket.
  func cancelContext() { contextCancelled = true }

  package func deliver(_ text: String, id: UUID) async -> Bool {
    guard let field = active?.field, active?.id == id else { return false }
    let same = matches(id)
    active = nil
    let request = teams.request
    defer { if teams.request == request { teams.finish() } }
    guard same, !Task.isCancelled, !text.isEmpty, text.utf8.count <= 131_072,
      !text.utf8.contains(where: { ($0 < 32 && $0 != 10) || $0 == 127 })
    else { return false }
    return await insert(field, text)
  }

  package func discard() {
    active = nil
    teams.finish()
  }
}
