import Darwin
import Foundation

/// A private JSON document: owner-only, size-limited and replaced atomically.
struct VoiceRulesFile {
  private static let byteLimit = 1_048_576
  let file: URL

  func checkDirectory() throws {
    var info = stat()
    guard lstat(file.deletingLastPathComponent().path, &info) == 0,
      info.st_uid == getuid(), info.st_mode & S_IFMT == S_IFDIR, info.st_mode & 0o777 == 0o700
    else { throw CocoaError(.fileReadNoPermission) }
  }

  func data() throws -> Data? {
    let fd = open(file.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW)
    if fd < 0 && errno == ENOENT { return nil }
    guard fd >= 0 else { throw CocoaError(.fileReadNoPermission) }
    defer { close(fd) }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_uid == getuid(), (info.st_mode & S_IFMT) == S_IFREG,
      info.st_mode & 0o077 == 0
    else { throw CocoaError(.fileReadNoPermission) }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
    let data = try handle.read(upToCount: Self.byteLimit + 1) ?? Data()
    guard data.count == info.st_size, data.count <= Self.byteLimit
    else { throw CocoaError(.fileReadCorruptFile) }
    return data
  }

  func read<Value: Decodable>(default empty: Value, fieldCount: (Value) -> Int) throws -> Value {
    guard let data = try data() else { return empty }
    let value = try JSONDecoder().decode(Value.self, from: data)
    guard Self.unambiguous(data, expected: fieldCount(value)) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return value
  }

  /// Reject duplicate or unknown keys and trailing commas accepted by JSONDecoder.
  /// Only count object fields outside quoted keys and values.
  private static func unambiguous(_ data: Data, expected: Int) -> Bool {
    guard let json = String(data: data, encoding: .utf8) else { return false }
    var fields = 0
    var quoted = false
    var escaped = false
    var comma = false
    for scalar in json.unicodeScalars {
      if quoted {
        if escaped {
          escaped = false
        } else if scalar == "\\" {
          escaped = true
        } else if scalar == "\"" {
          quoted = false
        }
        continue
      }
      switch scalar {
      case "\"": quoted = true
      case ":": fields += 1
      case "}", "]": if comma { return false }
      case " ", "\t", "\r", "\n": continue
      default: break
      }
      comma = scalar == ","
    }
    return fields == expected
  }

  func write(_ updated: some Encodable, using encoder: JSONEncoder = JSONEncoder()) throws {
    let data = try encoder.encode(updated)
    guard data.count <= Self.byteLimit else { throw CocoaError(.fileWriteOutOfSpace) }
    let directory = file.deletingLastPathComponent()
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    let temporary = directory.appending(path: UUID().uuidString)
    let fd = open(temporary.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
    guard fd >= 0 else { throw CocoaError(.fileWriteUnknown) }
    defer {
      close(fd)
      unlink(temporary.path)
    }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
    try handle.write(contentsOf: data)
    guard rename(temporary.path, file.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
  }
}
