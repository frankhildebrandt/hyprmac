import Foundation

@MainActor package final class ConfigWatch {
  /// Private files share the owner's runtime directory and require its validated reader.
  package init(privateFile: Bool = false) { self.privateFile = privateFile }
  private let privateFile: Bool
  private var watchers: [DispatchSourceFileSystemObject] = []
  private var pending: Task<Void, Never>?
  private var previous: Data?

  package func stop() {
    pending?.cancel()
    pending = nil
    for watcher in watchers { watcher.cancel() }
    watchers.removeAll()
  }

  package func start(_ url: URL, reload: @escaping @MainActor () -> Void) throws {
    let directory = url.deletingLastPathComponent()
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: privateFile ? [.posixPermissions: 0o700] : nil)
    if !privateFile { previous = try? Data(contentsOf: url) }
    stop()
    for path in [directory, url] {
      let fd = open(path.path, O_EVTONLY | O_CLOEXEC | (privateFile ? O_NOFOLLOW : 0))
      guard fd >= 0 else { continue }
      let source = DispatchSource.makeFileSystemObjectSource(
        fileDescriptor: fd, eventMask: [.write, .rename, .delete, .attrib], queue: .main)
      source.setEventHandler { [weak self] in
        guard let self, !self.watchers.isEmpty else { return }
        self.pending?.cancel()
        self.pending = Task {
          do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
          guard !Task.isCancelled else { return }
          let changed = self.privateFile || self.previous != (try? Data(contentsOf: url))
          try? self.start(url, reload: reload)
          if changed { reload() }
        }
      }
      source.setCancelHandler { close(fd) }
      watchers.append(source)
      source.resume()
    }
  }
}
