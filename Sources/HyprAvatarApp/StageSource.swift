import HyprAvatarControl

/// The figure or the room with the address of its module. Built-in ones have none.
package struct StageSource: Codable, Equatable, Sendable {
  package static let axo = StageSource(addon: "axo")
  package static let construct = StageSource(addon: "construct")

  package let addon: String
  package let source: String?
  /// The last calls of its functions. Built-in ones have none.
  package var calls: AddonCalls?

  init(addon: String, source: String? = nil) {
    self.addon = addon
    self.source = source
  }

  init(_ addon: Addon) {
    self.init(addon: addon.manifest.id, source: addon.source)
    calls = AddonCalls(of: addon)
  }

  /// The current version of the add-on, or nil if it is gone.
  func updated(_ addons: [String: Addon]) -> StageSource? {
    if source == nil { return self }
    guard let addon = addons[addon] else { return nil }
    var next = StageSource(addon)
    next.calls = calls?.carried(to: addon) ?? next.calls
    return next
  }
}
