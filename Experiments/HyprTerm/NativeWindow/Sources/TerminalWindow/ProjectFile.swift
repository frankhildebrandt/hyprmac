import Foundation

/// A checkout can supply three literal values. Never run its contents in an interpreter.
enum ProjectFile {
  private static let limit = 16 * 1024

  static func background(in directory: URL, fallback: BackgroundStyle) -> BackgroundStyle {
    var folder = directory
    while true {
      let file = folder.appending(path: ".hyprterm.lua", directoryHint: .notDirectory)
      let fd = open(file.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
      if fd >= 0 {
        defer { close(fd) }
        return read(fd, fallback: fallback) ?? fallback
      }
      guard errno == ENOENT, folder.path != "/" else { return fallback }
      folder.deleteLastPathComponent()
    }
  }

  private static func read(_ fd: Int32, fallback: BackgroundStyle) -> BackgroundStyle? {
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
      info.st_size > 0, info.st_size <= limit
    else { return nil }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
    guard let data = try? file.read(upToCount: limit + 1), data.count == info.st_size,
      let source = String(data: data, encoding: .utf8)
    else { return nil }

    var opacity = fallback.opacity
    var shader = fallback.shaderStyle.shader
    var strength = fallback.shaderStyle.opacity
    var seen = Set<Substring>()
    for line in source.split(whereSeparator: \.isNewline) {
      if line.wholeMatch(of: /\h*(?:--.*)?/) != nil { continue }
      guard
        let match = line.wholeMatch(
          of:
            /\h*option\h*\(\h*("[a-z_]+"|'[a-z_]+')\h*,\h*("[a-z-]+"|'[a-z-]+'|\d*\.?\d+)\h*\)\h*;?\h*(?:--.*)?/
        )
      else { return nil }
      let key = match.1.dropFirst().dropLast()
      guard seen.insert(key).inserted else { return nil }
      switch key {
      case "background_shader":
        guard
          let value = WindowSettings.BackgroundShader(
            rawValue: String(match.2.dropFirst().dropLast()))
        else { return nil }
        shader = value
      case "background_opacity", "background_shader_opacity":
        guard let value = Double(match.2), (0...1).contains(value) else { return nil }
        if key == "background_opacity" { opacity = value } else { strength = value }
      default: return nil
      }
    }
    return BackgroundStyle(
      opacity: opacity, shaderStyle: ShaderStyle(shader: shader, opacity: strength))
  }
}
