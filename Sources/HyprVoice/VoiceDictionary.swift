import Darwin
import Foundation
import HyprIPC

package struct VoiceDictionary {
  private static let byteLimit = 1_048_576
  package static let location = Endpoint.voice.directory(session: nil)
    .appending(path: "dictionary.json")
  let file: URL
  package private(set) var words: [VoiceWord] = []
  package private(set) var invalid = false

  init(file: URL) { self.file = file }

  package func entry(for word: VoiceWord) -> VoiceWord? {
    let key = VoiceProfile.vocabularyKey(word.spelling)
    return words.first {
      $0.bundle == word.bundle && VoiceProfile.vocabularyKey($0.spelling) == key
    }
  }

  package mutating func reload() {
    do {
      words = try read()
      invalid = false
    } catch {
      invalid = true
    }
  }

  private func read() throws -> [VoiceWord] {
    let fd = open(file.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW)
    if fd < 0 && errno == ENOENT { return [] }
    guard fd >= 0 else { throw CocoaError(.fileReadNoPermission) }
    defer { close(fd) }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_uid == getuid(), (info.st_mode & S_IFMT) == S_IFREG,
      info.st_mode & 0o077 == 0
    else { throw CocoaError(.fileReadNoPermission) }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
    guard let data = try handle.read(upToCount: Self.byteLimit + 1),
      data.count == info.st_size, data.count <= Self.byteLimit
    else { throw CocoaError(.fileReadCorruptFile) }
    let saved = try JSONDecoder().decode([VoiceWord].self, from: data)
    guard Self.unambiguous(data, entries: saved.count) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    try VoiceWord.validate(saved)
    return saved
  }

  /// JSONDecoder accepts duplicate keys and trailing commas. Each decoded word already
  /// requires four distinct fields, so any extra field makes the consent record ambiguous.
  private static func unambiguous(_ data: Data, entries: Int) -> Bool {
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
    return fields == entries * 4
  }

  package mutating func save(_ word: VoiceWord, replacing original: VoiceWord? = nil) throws {
    var updated = words
    if let original {
      guard let index = words.firstIndex(of: original) else { throw CocoaError(.fileReadUnknown) }
      updated[index] = word
    } else {
      updated.append(word)
    }
    try write(updated)
  }

  package mutating func remove(_ word: VoiceWord) throws {
    guard words.contains(word) else { throw CocoaError(.fileReadUnknown) }
    try write(words.filter { $0 != word })
  }

  /// Never let a stale edit overwrite a newer decision or a file we cannot read.
  private mutating func write(_ updated: [VoiceWord]) throws {
    let previous = words
    reload()
    guard !invalid, words == previous else { throw CocoaError(.fileReadCorruptFile) }
    try VoiceWord.validate(updated)
    let data = try JSONEncoder().encode(updated)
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
    words = updated
  }
}
