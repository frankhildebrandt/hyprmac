import Foundation
import HyprAvatarControl
import HyprIPC

/// The add-ons of the app and the installed ones on disk. Every one lives in a folder named after its ID.
struct AddonStore {
  /// A checked copy that is not installed yet.
  struct Delivery {
    let folder: URL
    let manifest: AddonManifest
  }

  private(set) var addons: [String: Addon] = [:]
  /// Why an installed add-on cannot be used, by the name of its folder.
  private(set) var damaged: [String: String] = [:]
  private let directory: URL
  /// The folders that come with the app.
  private let bundled: URL?
  private var revision = 0
  private var files: FileManager { .default }

  init(_ directory: URL, bundled: URL? = nil) {
    self.directory = directory
    self.bundled = bundled
  }

  private static let waiting = ".waiting-"

  /// Read what is installed. Returns complete copies that still wait for an answer, unfinished ones go.
  mutating func load() throws -> [Delivery] {
    var deliveries: [String: Delivery] = [:]
    try files.createDirectory(at: directory, withIntermediateDirectories: true)
    (addons, damaged) = (try own(), [:])
    for name in try files.contentsOfDirectory(atPath: directory.path).sorted() {
      let folder = directory.appending(path: name)
      if name.hasPrefix(Self.waiting), let manifest = try? AddonFolder(folder).manifest,
        deliveries[manifest.id] == nil
      {
        deliveries[manifest.id] = Delivery(folder: folder, manifest: manifest)
      } else if name.hasPrefix(".") {
        try files.removeItem(at: folder)
      } else {
        do { addons[name] = try installed(name) } catch {
          damaged[name] = error.localizedDescription
        }
      }
    }
    return Array(deliveries.values)
  }

  private func own() throws -> [String: Addon] {
    guard let bundled else { return [:] }
    return try Dictionary(
      uniqueKeysWithValues: AddonManifest.bundled.map { id in
        let folder = try AddonFolder(bundled.appending(path: id), isBundled: true)
        return (id, Addon(manifest: folder.manifest, revision: 0))
      })
  }

  private func installed(_ name: String) throws -> Addon {
    let manifest = try AddonFolder(directory.appending(path: name)).manifest
    guard manifest.id == name else {
      throw CommandError("The folder is called \(name), but its add-on has the id \(manifest.id)")
    }
    return Addon(manifest: manifest, revision: revision)
  }

  /// Copy first and check the copy, so that later edits of the source change nothing.
  func take(_ source: URL) throws -> Delivery {
    let name = UUID().uuidString
    let folder = directory.appending(path: ".incoming-" + name)
    do {
      try AddonFolder(source).copy(to: folder)
      let manifest = try AddonFolder(folder).manifest
      let complete = directory.appending(path: Self.waiting + name)
      try files.moveItem(at: folder, to: complete)
      return Delivery(folder: complete, manifest: manifest)
    } catch {
      try? files.removeItem(at: folder)
      throw error
    }
  }

  func discard(_ delivery: Delivery) { try? files.removeItem(at: delivery.folder) }

  mutating func add(_ delivery: Delivery) throws {
    let id = delivery.manifest.id
    let target = directory.appending(path: id)
    if files.fileExists(atPath: target.path) {
      _ = try files.replaceItemAt(target, withItemAt: delivery.folder)
    } else {
      try files.moveItem(at: delivery.folder, to: target)
    }
    revision += 1
    addons[id] = Addon(manifest: delivery.manifest, revision: revision)
    damaged[id] = nil
  }

  /// Whether this folder holds a person that the app has cut out of a recording.
  func isRecording(_ id: String) -> Bool {
    files.fileExists(atPath: directory.appending(path: id + "/" + TakeFolder.clip).path)
  }

  /// The sound and the words of a recording. Only its own folder holds them.
  func recording(_ id: String) -> TakeSound? {
    addons[id].flatMap { _ in try? TakeSound(in: directory.appending(path: id)) }
  }

  mutating func remove(_ id: String) throws {
    guard addons[id] != nil || damaged[id] != nil else {
      throw CommandError("Unknown add-on " + id)
    }
    try files.removeItem(at: directory.appending(path: id))
    addons[id] = nil
    damaged[id] = nil
  }
}
