import Foundation

extension LauncherEntry {
  private static let folders = [
    URL(filePath: "/Applications"), URL(filePath: "/System/Applications"),
    Paths.home.appending(path: "Applications"),
    URL(filePath: "/System/Library/CoreServices/Finder.app"),
  ]

  /// Find each app once, also inside folders, but never helpers inside another app. Safari is a
  /// hidden link, so hidden files count too. The file name finds translated apps.
  static func apps(in folders: [URL] = Self.folders) -> [LauncherEntry] {
    var seen = Set<String>()
    return folders.flatMap(bundles).compactMap { url in
      guard let bundle = Bundle(url: url)?.bundleIdentifier, seen.insert(bundle).inserted else {
        return nil
      }
      let name = FileManager.default.displayName(atPath: url.path)
      return LauncherEntry(
        kind: .app, title: name.hasSuffix(".app") ? String(name.dropLast(4)) : name,
        alias: url.deletingPathExtension().lastPathComponent, bundle: bundle,
        steps: [["app.open", bundle]])
    }
    .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
  }

  private static func bundles(in folder: URL) -> [URL] {
    if folder.pathExtension == "app" { return [folder] }
    let files = FileManager.default.enumerator(
      at: folder, includingPropertiesForKeys: nil, options: .skipsPackageDescendants)
    return files?.compactMap { $0 as? URL }.filter { $0.pathExtension == "app" } ?? []
  }
}
