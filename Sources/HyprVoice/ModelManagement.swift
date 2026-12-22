import Foundation

extension ModelLibrary {
  @concurrent func ready() async -> Set<VoiceChoice> {
    guard available else { return [] }
    return Set(
      VoiceChoice.allCases.filter { choice in
        guard let speech = pack(choice), !Task.isCancelled else { return false }
        return (try? storage.verify(speech)) != nil
      })
  }
}

extension VoiceSetup {
  package func useApple(_ locale: String, engine: AppleSpeech = .standard) {
    var selected = overrides
    selected.model = engine.choice
    selected.locale = locale
    overrides = selected
  }

  package func refreshModels() async {
    guard downloading == nil else { return }
    let previous = available
    let ready = await library.ready()
    if !Task.isCancelled && downloading == nil && previous == available { available = ready }
  }

  /// Installing a pack does not change the active transcription model.
  package func download(_ choice: VoiceChoice) {
    guard transfer == nil, !available.contains(choice), let pack = library.pack(choice) else {
      return
    }
    guard library.available else {
      downloadError = choice
      return
    }
    downloading = choice
    downloadError = nil
    received = 0
    transfer = Task { [storage = library.storage, fetch] in
      defer {
        if case .cancelDownload = proposal { proposal = nil }
        downloading = nil
        transfer = nil
      }
      let (values, feed) = AsyncStream<Int>.makeStream(bufferingPolicy: .bufferingNewest(1))
      let updates = Task {
        for await count in values where count - received >= max(1, pack.total / 500) {
          received = count
        }
      }
      defer {
        feed.finish()
        updates.cancel()
      }
      do {
        try await storage.install(pack, fetch: fetch) { feed.yield($0) }
        available.insert(choice)
      } catch {
        if !Task.isCancelled { downloadError = choice }
      }
    }
  }

  package func cancelDownload() { transfer?.cancel() }
}
