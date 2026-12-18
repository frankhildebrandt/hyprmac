import Foundation

@MainActor final class ConfigWatch {
  private var watchers: [DispatchSourceFileSystemObject] = []
  private var pending: Task<Void, Never>?
  private var previous: Data?

  func start(_ url: URL, reload: @escaping @MainActor () -> Void) throws {
    let directory = url.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    previous = try? Data(contentsOf: url)
    for watcher in watchers { watcher.cancel() }
    watchers.removeAll()
    for path in [directory, url] {
      let fd = open(path.path, O_EVTONLY | O_CLOEXEC)
      guard fd >= 0 else { continue }
      let source = DispatchSource.makeFileSystemObjectSource(
        fileDescriptor: fd, eventMask: [.write, .rename, .delete], queue: .main)
      source.setEventHandler { [weak self] in
        guard let self else { return }
        self.pending?.cancel()
        self.pending = Task {
          do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
          let changed = self.previous != (try? Data(contentsOf: url))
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

extension Host {
  func reload() throws {
    do {
      var candidate = Settings()
      try candidate.reload(Paths.config)
      if testPID == nil && enabled { try keys.replace(candidate.bindings) }
      let placementChanged = candidate.workspaceRules != settings.workspaceRules
      settings = candidate
      history.record("config.loaded")
      configError = ""
      if placementChanged { applyWorkspaceRules() } else { apply() }
    } catch {
      configError = error.localizedDescription
      throw error
    }
  }

  func performCommand(_ args: [String]) {
    if args.first?.hasPrefix("browser.") == true {
      Task {
        do {
          try await BrowserBinding.send(args, session: Paths.test, launch: BrowserBinding.launch)
        } catch { failure = error.localizedDescription }
      }
      return
    }
    do { _ = try execute(args) } catch { failure = error.localizedDescription }
  }
}
