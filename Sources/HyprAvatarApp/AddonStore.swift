import Foundation
import HyprAvatarControl
import HyprIPC

/// The installed add-ons on disk. Every one lives in a folder named after its ID.
struct AddonStore {
  /// A checked copy that is not installed yet.
  struct Delivery {
    let folder: URL
    let manifest: AddonManifest
  }

  private(set) var addons: [String: Addon] = [:]
  private(set) var damaged: [String] = []
  private let directory: URL
  private var revision = 0
  private var files: FileManager { .default }

  init(_ directory: URL) { self.directory = directory }

  private static let waiting = ".waiting-"

  /// Read what is installed. Returns complete copies that still wait for an answer, unfinished ones go.
  mutating func load() throws -> [Delivery] {
    var deliveries: [String: Delivery] = [:]
    try files.createDirectory(at: directory, withIntermediateDirectories: true)
    (addons, damaged) = ([:], [])
    for name in try files.contentsOfDirectory(atPath: directory.path).sorted() {
      let folder = directory.appending(path: name)
      if name.hasPrefix(Self.waiting), let manifest = try? AddonFolder(folder).manifest,
        deliveries[manifest.id] == nil
      {
        deliveries[manifest.id] = Delivery(folder: folder, manifest: manifest)
      } else if name.hasPrefix(".") {
        try files.removeItem(at: folder)
      } else if let manifest = try? AddonFolder(folder).manifest, manifest.id == name {
        addons[name] = Addon(manifest: manifest, revision: revision)
      } else {
        damaged.append(name)
      }
    }
    return Array(deliveries.values)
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
    damaged.removeAll { $0 == id }
  }

  mutating func remove(_ id: String) throws {
    guard addons[id] != nil || damaged.contains(id) else {
      throw CommandError("Unknown add-on " + id)
    }
    try files.removeItem(at: directory.appending(path: id))
    addons[id] = nil
    damaged.removeAll { $0 == id }
  }
}
