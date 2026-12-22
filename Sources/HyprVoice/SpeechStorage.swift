import CryptoKit
import Darwin
import Foundation

package struct SpeechStorage: Sendable {
  package typealias Progress = @Sendable (Int) -> Void
  package typealias Fetch =
    @Sendable (SpeechPack.File, URL, @escaping Progress) async throws -> Void
  let root: URL

  package init(root: URL = URL.applicationSupportDirectory.appending(path: "HyprVoice/Models")) {
    self.root = root
  }

  package func folder(_ pack: SpeechPack) -> URL { root.appending(component: pack.revision) }

  package func installed(_ pack: SpeechPack) -> Bool {
    let path = folder(pack)
    return (try? path.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])).map {
      $0.isDirectory == true && $0.isSymbolicLink != true
        && pack.files.allSatisfy { $0.present(in: path) }
    } ?? false
  }

  package func verify(_ pack: SpeechPack) throws {
    guard installed(pack) else { throw VoiceFailure.missingModel }
    for file in pack.files { try file.verify(in: folder(pack)) }
  }

  /// Publish a complete revision in one rename. Cancellation and failures remove only our stage.
  @concurrent package func install(
    _ pack: SpeechPack, fetch: Fetch, progress: @escaping Progress = { _ in }
  ) async throws {
    if (try? verify(pack)) != nil { return progress(pack.total) }
    try Task.checkCancellation()
    let fs = FileManager.default
    let stage = root.appending(component: ".download-" + UUID().uuidString)
    try fs.createDirectory(
      at: stage, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    defer { try? fs.removeItem(at: stage) }
    var finished = 0
    for file in pack.files {
      try Task.checkCancellation()
      try await fetch(file, stage.appending(component: file.name)) { [finished] received in
        progress(finished + max(0, min(received, file.size)))
      }
      try file.verify(in: stage)
      finished += file.size
      progress(finished)
    }
    try Task.checkCancellation()
    let final = folder(pack)
    if fs.fileExists(atPath: final.path) {
      _ = try fs.replaceItemAt(final, withItemAt: stage)
    } else {
      try fs.moveItem(at: stage, to: final)
    }
  }
}

extension SpeechPack.File {
  fileprivate func present(in folder: URL) -> Bool {
    var info = stat()
    return lstat(folder.appending(component: name).path, &info) == 0
      && info.st_mode & S_IFMT == S_IFREG && info.st_size == size && info.st_uid == getuid()
  }

  fileprivate func verify(in folder: URL) throws {
    guard present(in: folder) else { throw VoiceFailure.missingModel }
    let file = try FileHandle(forReadingFrom: folder.appending(component: name))
    defer { try? file.close() }
    let value: String
    if name.hasSuffix(".txt") {
      var blob = Insecure.SHA1()
      blob.update(data: Data("blob \(size)\0".utf8))
      value = try checksum(file, with: blob)
    } else {
      value = try checksum(file, with: SHA256())
    }
    guard value == digest else { throw VoiceFailure.missingModel }
  }

  private func checksum<H: HashFunction>(_ file: FileHandle, with hash: H) throws -> String {
    var hasher = hash
    while let chunk = try file.read(upToCount: 1_048_576), !chunk.isEmpty {
      try Task.checkCancellation()
      hasher.update(data: chunk)
    }
    return hasher.finalize().map { String(format: "%02x", $0) }.joined()
  }
}
