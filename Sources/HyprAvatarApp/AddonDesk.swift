import Foundation
import HyprAvatarControl
import HyprIPC

/// Ask the user about a new add-on. The answer may come at any later time.
package typealias AddonConsent =
  @MainActor (AddonManifest, _ answer: @escaping @MainActor (Bool) -> Void) -> Void

/// Installs add-ons. A new one waits for the user, an update of a known one does not.
@MainActor final class AddonDesk {
  private var store: AddonStore
  private var pending: AddonStore.Delivery?
  private let confirm: AddonConsent
  private let changed: () -> Void

  init(directory: URL, confirm: @escaping AddonConsent, changed: @escaping () -> Void) {
    store = AddonStore(directory)
    self.confirm = confirm
    self.changed = changed
  }

  var addons: [String: Addon] { store.addons }
  var waiting: String? { pending?.manifest.id }

  func load() throws { try store.load() }

  var sorted: [Addon] { addons.values.sorted { $0.manifest.id < $1.manifest.id } }

  /// Every add-on with its prompt. Figures and rooms also describe their functions here.
  func list(on stage: [String]) throws -> Message {
    let addons = try sorted.map(\.manifest).map { addon in
      var message = addon.introduction
      message["kind"] = addon.kind.rawValue
      if addon.kind != .prop {
        message["functions"] = try addon.declaredFunctions()
        message["onStage"] = stage.contains(addon.id)
      }
      return message
    }
    return ["addons": addons, "damaged": store.damaged]
  }

  /// Every prop with its prompt, its functions and the IDs under which it is on the stage.
  func props(on stage: [Prop]) throws -> Message {
    let props = sorted.map(\.manifest).filter { $0.kind == .prop }
    return [
      "props": try props.map { prop in
        var message = prop.introduction
        message["functions"] = try prop.declaredFunctions()
        message["onStage"] = stage.filter { $0.addon == prop.id }.map(\.id)
        return message
      }
    ]
  }

  func install(_ folder: String) throws -> Message {
    guard pending == nil else {
      throw CommandError("Another add-on is waiting for the user on the Mac")
    }
    let delivery = try store.take(URL(filePath: folder))
    let id = delivery.manifest.id
    let known = addons[id] != nil
    if known {
      try finish(delivery)
    } else {
      pending = delivery
      confirm(delivery.manifest) { [weak self] in self?.answer($0) }
    }
    return ["accepted": true, "addon": id, "confirmationRequired": !known]
  }

  func remove(_ id: String) throws {
    try store.remove(id)
    changed()
  }

  private func answer(_ agreed: Bool) {
    guard let delivery = pending else { return }
    pending = nil
    guard agreed else { return store.discard(delivery) }
    do { try finish(delivery) } catch { NSLog("%@", error.localizedDescription) }
  }

  private func finish(_ delivery: AddonStore.Delivery) throws {
    do { try store.add(delivery) } catch {
      store.discard(delivery)
      throw error
    }
    changed()
  }
}
