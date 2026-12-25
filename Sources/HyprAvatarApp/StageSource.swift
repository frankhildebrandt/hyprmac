import HyprAvatarControl

/// The figure or the room with the address of its module. Built-in ones have none.
struct StageSource: Codable, Equatable, Sendable {
  static let axo = StageSource(addon: "axo")
  static let construct = StageSource(addon: "construct")

  let addon: String
  let source: String?
  /// The last calls of its functions. Built-in ones have none.
  var calls: AddonCalls?

  /// The walls that a room declares.
  private(set) var space: RoomSpace?
  /// The size of a figure, as soon as the stage has measured it.
  var box: Box?

  init(addon: String, source: String? = nil) {
    self.addon = addon
    self.source = source
  }

  init(_ addon: Addon) {
    self.init(addon: addon.manifest.id, source: addon.source)
    calls = AddonCalls(of: addon)
    space = addon.manifest.space
  }

  /// The current version of the add-on, or nil if it is gone.
  func updated(_ addons: [String: Addon]) -> StageSource? {
    if source == nil { return self }
    guard let addon = addons[addon] else { return nil }
    var next = StageSource(addon)
    next.calls = calls?.carried(to: addon) ?? next.calls
    if next.source == source { next.box = box }
    return next
  }
}
