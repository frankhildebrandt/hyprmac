import Darwin
import Foundation
import HyprIPC

extension ToolDiscovery {
  /// Older test sessions have no installation fixtures and must never consult this Mac's apps.
  var staticTestSession: Bool {
    guard let session else { return false }
    let path = Endpoint.desktop.directory(session: session).appending(path: "Applications").path
    var info = stat()
    return fstatat(AT_FDCWD, path, &info, AT_SYMLINK_NOFOLLOW_ANY) != 0 && errno == ENOENT
  }

  private var applicationDirectories: [URL] {
    if let session {
      return [Endpoint.desktop.directory(session: session).appending(path: "Applications")]
    }
    return [
      URL(filePath: "/Applications", directoryHint: .isDirectory),
      FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications"),
    ]
  }

  func installed(_ app: ToolApp) -> [Command] {
    for root in applicationDirectories {
      let contents = root.appending(path: app.rawValue + ".app/Contents")
      let directory = open(contents.path, O_RDONLY | O_CLOEXEC | O_DIRECTORY | O_NOFOLLOW_ANY)
      guard directory >= 0 else { continue }
      defer { close(directory) }
      guard matches(app, directory: directory) else { continue }
      do {
        guard let data = try read("Resources/HyprTools.json", in: directory) else {
          return legacyCommands(app)
        }
        return try catalogs.read(app, .bundle(data)) { try app.readCatalog(data) }
      } catch {
        return []
      }
    }
    return []
  }

  private func matches(_ app: ToolApp, directory: Int32) -> Bool {
    var executable = stat()
    guard let data = try? read("Info.plist", in: directory),
      let info = try? PropertyListSerialization.propertyList(
        from: data, format: nil) as? [String: Any],
      info["CFBundleIdentifier"] as? String == app.bundleIdentifier,
      info["CFBundleExecutable"] as? String == app.rawValue,
      info["CFBundlePackageType"] as? String == "APPL",
      fstatat(directory, "MacOS/" + app.rawValue, &executable, AT_SYMLINK_NOFOLLOW_ANY) == 0
    else { return false }
    return executable.st_mode & S_IFMT == S_IFREG && executable.st_mode & 0o111 != 0
      && executable.st_size > 0
  }

  /// Pin all reads to the same bundle. Only an absent file identifies a legacy build.
  private func read(_ path: String, in directory: Int32) throws -> Data? {
    let fd = openat(directory, path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW_ANY | O_NONBLOCK)
    if fd < 0 && errno == ENOENT { return nil }
    guard fd >= 0 else { throw CommandError("Unreadable app metadata") }
    defer { close(fd) }
    var file = stat()
    guard fstat(fd, &file) == 0, file.st_mode & S_IFMT == S_IFREG,
      file.st_size > 0, file.st_size <= ToolApp.catalogLimit,
      let data = try FileHandle(fileDescriptor: fd, closeOnDealloc: false)
        .read(upToCount: Int(file.st_size) + 1), data.count == file.st_size
    else { throw CommandError("Invalid app metadata") }
    return data
  }
}
