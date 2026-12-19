import Foundation

struct ProjectFile {
  let root: URL
  let declarations: ProjectDeclarations
  private static let limit = 16 * 1024

  static func nearest(to directory: URL, fallback: BackgroundStyle) -> Self? {
    var folder = directory
    while true {
      let file = folder.appending(path: ".hyprterm.lua", directoryHint: .notDirectory)
      let fd = open(file.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
      if fd >= 0 {
        defer { close(fd) }
        guard let declarations = read(fd, fallback: fallback) else { return nil }
        return Self(root: folder, declarations: declarations)
      }
      guard errno == ENOENT, folder.path != "/" else { return nil }
      folder.deleteLastPathComponent()
    }
  }

  private static func read(_ fd: Int32, fallback: BackgroundStyle) -> ProjectDeclarations? {
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
      info.st_size > 0, info.st_size <= limit
    else { return nil }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
    guard let data = try? file.read(upToCount: limit + 1), data.count == info.st_size,
      let source = String(data: data, encoding: .utf8)
    else { return nil }
    return ProjectDeclarations(source, fallback: fallback)
  }
}
