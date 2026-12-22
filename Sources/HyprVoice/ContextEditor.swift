extension VoiceSetup {
  package var contextBundles: [String] {
    settings.contextApps.union(contexts.modes.keys).sorted()
  }
}

/// Switching apps discards any unconfirmed selection, including a pending grant.
@MainActor package struct ContextEditor {
  package private(set) var bundle = ""
  private var previous: FieldContext?
  package var mode: FieldContext?

  package init() {}

  package var canSave: Bool { ContextRules.valid(bundle) && previous != mode }

  package mutating func select(_ id: String, in setup: VoiceSetup) {
    setup.contextSaveFailed = false
    bundle = id
    previous = setup.contexts.modes[id]
    mode = previous
  }

  @discardableResult package mutating func save(in setup: VoiceSetup) -> Bool {
    guard canSave else { return false }
    let change = ContextChange(bundle: bundle, mode: mode, previous: previous)
    guard setup.saveContext(change) else {
      let current = setup.contexts.modes[bundle]
      if current != previous {
        previous = current
        mode = current
      }
      return false
    }
    previous = mode
    return true
  }
}
