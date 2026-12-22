import Foundation
import HyprVoice
import Testing

@Test func localSpeechPackagesPinEveryModelInputToARevisionAndSize() throws {
  #expect(VoiceChoice.apple.pack == nil)
  #expect(VoiceChoice.openai.pack == nil)
  for (choice, bytes) in [
    (VoiceChoice.whisperTiny, 103_609_903), (.whisperBase, 160_609_290),
    (.whisperSmall, 375_485_327), (.parakeet, 671_607_391),
  ] {
    let pack = try #require(choice.pack)
    #expect(pack.total == bytes)
    #expect(pack.files.count == (choice == .parakeet ? 4 : 3))
    #expect(pack.files.last?.name.hasSuffix("tokens.txt") == true)
    for file in pack.files {
      #expect(file.url.scheme == "https")
      #expect(file.url.host == "huggingface.co")
      #expect(file.url.lastPathComponent == file.name)
      #expect(file.url.path.contains("/resolve/" + pack.revision + "/"))
      #expect(pack.revision.count == 40)
      #expect(file.digest.count == (file.name.hasSuffix(".txt") ? 40 : 64))
    }
  }
}

private let sample = SpeechPack(
  "example/model", "revision",
  [
    ("model.onnx", 3, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
    ("tokens.txt", 3, "f2ba8f84ab5c1bce84a7b441cb1959cfc7093b7f"),
  ])

@Test func downloadsPublishOnlyCompleteVerifiedSetsAndLeaveNoStagingFiles() async throws {
  let root = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
  let store = SpeechStorage(root: root)
  defer { try? FileManager.default.removeItem(at: root) }
  #expect(!store.installed(sample))
  let (progress, feed) = AsyncStream<Int>.makeStream()
  try await store.install(
    sample,
    fetch: { file, destination, update in
      #expect(!store.installed(sample))
      #expect(destination.lastPathComponent == file.name)
      try Data("abc".utf8).write(to: destination)
      update(2)
    }, progress: { feed.yield($0) })
  feed.finish()
  #expect(await progress.reduce(into: [Int]()) { $0.append($1) } == [2, 3, 5, 6])
  #expect(store.installed(sample))
  try store.verify(sample)
  try await store.install(sample, fetch: { _, _, _ in Issue.record("Re-downloaded") })
  let directory = store.folder(sample)
  #expect(
    try FileManager.default.contentsOfDirectory(atPath: root.path) == [directory.lastPathComponent])
  try Data("abd".utf8).write(to: directory.appending(component: "model.onnx"))
  #expect(throws: VoiceFailure.self) { try store.verify(sample) }
}

@Test func interruptedOrCorruptDownloadsDoNotBecomeAvailableAndCanBeRetried() async throws {
  let root = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
  let store = SpeechStorage(root: root)
  defer { try? FileManager.default.removeItem(at: root) }
  for mode in ["short", "wrong", "cancel", "link"] {
    await #expect(throws: (any Error).self) {
      try await store.install(
        sample,
        fetch: { file, url, _ in
          if file.name == "tokens.txt" {
            if mode == "cancel" { throw CancellationError() }
            if mode == "link" {
              try FileManager.default.createSymbolicLink(
                atPath: url.path, withDestinationPath: "model.onnx")
              return
            }
            try Data((mode == "short" ? "a" : "bad").utf8).write(to: url)
          } else {
            try Data("abc".utf8).write(to: url)
          }
        })
    }
    #expect(!store.installed(sample))
    #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
  }
  try await store.install(sample, fetch: { _, url, _ in try Data("abc".utf8).write(to: url) })
  #expect(store.installed(sample))
}

@Test func modelTransfersAcceptOnlyHTTPSOnTheModelHosts() {
  for host in [
    "huggingface.co", "cdn-lfs.hf.co", "cas-bridge.xethub.hf.co", "cdn-lfs-us-1.huggingface.co",
  ] {
    #expect(ModelDownload.allows(URL(string: "https://" + host + "/files?a=b")))
  }
  for url in [
    "https://huggingface.co.example.net/", "https://evil-hf.co/a", "file:///tmp/b",
    "http://huggingface.co/file", "https://user@huggingface.co/", "https://hf.co:3000/a",
  ] {
    #expect(!ModelDownload.allows(URL(string: url)))
  }
}
