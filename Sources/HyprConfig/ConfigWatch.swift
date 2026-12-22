import Foundation

@MainActor package final class ConfigWatch {
  /// Private files need the owner's validated reader even when only their permissions changed.
  package init(compareContents: Bool = true) { self.compareContents = compareContents }
  private let compareContents: Bool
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
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    if compareContents { previous = try? Data(contentsOf: url) }
    stop()
    for path in [directory, url] {
      let fd = open(path.path, O_EVTONLY | O_CLOEXEC | (compareContents ? 0 : O_NOFOLLOW))
      guard fd >= 0 else { continue }
      let source = DispatchSource.makeFileSystemObjectSource(
        fileDescriptor: fd, eventMask: [.write, .rename, .delete, .attrib], queue: .main)
      source.setEventHandler { [weak self] in
        guard let self, !self.watchers.isEmpty else { return }
        self.pending?.cancel()
        self.pending = Task {
          do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
          guard !Task.isCancelled else { return }
          let changed = !self.compareContents || self.previous != (try? Data(contentsOf: url))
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
