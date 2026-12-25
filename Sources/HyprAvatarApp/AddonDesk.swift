import Foundation
import HyprAvatarControl
import HyprIPC

/// Ask the user about new add-ons. The answer may come at any later time.
typealias AddonConsent =
  @MainActor ([AddonManifest], _ answer: @escaping @MainActor (Bool) -> Void) -> Void

/// Installs add-ons. A new one waits for the user, an update of a known one or a design without any code does not.
@MainActor final class AddonDesk {
  private var store: AddonStore
  /// What the open question is about.
  private var asked: [AddonStore.Delivery] = []
  /// What arrived during the question.
  private var waiting: [AddonStore.Delivery] = []
  private let confirm: AddonConsent
  private let changed: () -> Void
  /// Called with the reason if an add-on does not come although the user has agreed to it.
  private let failed: (AddonManifest, _ reason: String) -> Void

  init(
    directory: URL, bundled: URL, confirm: @escaping AddonConsent, changed: @escaping () -> Void,
    failed: @escaping (AddonManifest, _ reason: String) -> Void
  ) {
    store = AddonStore(directory, bundled: bundled)
    self.confirm = confirm
    self.changed = changed
    self.failed = failed
  }

  var addons: [String: Addon] { store.addons }
  var pending: [String] { Set((asked + waiting).map(\.manifest.id)).sorted() }

  /// Read what the app brings along, what is installed and what an earlier run left open.
  func load() throws { waiting = try store.load() }

  var sorted: [Addon] { addons.values.sorted { $0.manifest.id < $1.manifest.id } }

  /// Every installed add-on and the live figure with its prompt. The props of the app stand in a list of their own.
  /// Figures and rooms also describe their functions here, a room also where the figure can stand.
  func list(on stage: [String]) throws -> Message {
    let installed = sorted.map(\.manifest).filter {
      $0.kind != .prop || !AddonManifest.bundled.contains($0.id)
    }
    let addons = try installed.map { addon in
      var message = addon.introduction
      message["kind"] = addon.kind.rawValue
      message["gestures"] = addon.gestures?.map(\.rawValue)
      message["moods"] = addon.moods?.map(\.rawValue)
      if addon.kind == .room {
        message["space"] = try Wire.message(addon.space ?? RoomSpace())
      }
      if addon.kind != .prop {
        if addon.kind != .design { message["functions"] = try addon.declaredFunctions() }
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
    let delivery = try store.take(URL(filePath: folder))
    let id = delivery.manifest.id
    let isHarmless = addons[id] != nil || delivery.manifest.kind == .design
    if isHarmless {
      try finish(delivery)
    } else {
      waiting.filter { $0.manifest.id == id }.forEach(store.discard)
      waiting.removeAll { $0.manifest.id == id }
      waiting.append(delivery)
      ask()
    }
    return ["accepted": true, "addon": id, "confirmationRequired": !isHarmless]
  }

  /// Every ID that a new add-on cannot have.
  var taken: Set<String> { Set(addons.keys).union(store.damaged.keys).union(pending) }

  /// A new recording only takes the place of an earlier one.
  func checkRecording(_ id: String) throws {
    guard !taken.contains(id) || store.isRecording(id) else {
      throw CommandError("\(id) is another add-on. Choose a different id for the recording.")
    }
  }

  /// The app has made this figure itself, so it asks nobody.
  func add(recording folder: URL, _ id: String) throws {
    try checkRecording(id)
    try finish(store.take(folder))
  }

  func recording(_ id: String) -> TakeSound? { store.recording(id) }

  func remove(_ id: String) throws {
    try store.remove(id)
    changed()
  }

  /// One question at a time covers everything that waits.
  func ask() {
    guard asked.isEmpty, !waiting.isEmpty else { return }
    asked = waiting.sorted { $0.manifest.id < $1.manifest.id }
    waiting = []
    confirm(asked.map(\.manifest)) { [weak self] in self?.answer($0) }
  }

  /// Newer versions of an accepted add-on need no question of their own.
  private func answer(_ agreed: Bool) {
    let deliveries = asked
    asked = []
    if agreed { deliveries.forEach(accept) } else { deliveries.forEach(store.discard) }
    let updates = waiting.filter { addons[$0.manifest.id] != nil }
    waiting.removeAll { addons[$0.manifest.id] != nil }
    updates.forEach(accept)
    ask()
  }

  private func accept(_ delivery: AddonStore.Delivery) {
    do { try finish(delivery) } catch { failed(delivery.manifest, error.localizedDescription) }
  }

  private func finish(_ delivery: AddonStore.Delivery) throws {
    do {
      try checkKind(delivery.manifest)
      try store.add(delivery)
    } catch {
      store.discard(delivery)
      throw error
    }
    changed()
  }

  /// The stage may use the known add-on as a figure, a room or a prop right now.
  private func checkKind(_ new: AddonManifest) throws {
    guard let kind = addons[new.id]?.manifest.kind, kind != new.kind else { return }
    throw CommandError(
      "\(new.id) is installed as \(kind.rawValue). Remove it first or choose another ID for the \(new.kind.rawValue)."
    )
  }
}
