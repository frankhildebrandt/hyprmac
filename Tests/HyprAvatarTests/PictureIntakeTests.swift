import Foundation
import HyprIPC
import Synchronization
import Testing

@testable import HyprAvatarApp

/// Reads files that are all damaged. Every reading takes a moment.
private final class Damaged: Sendable {
  let store: PictureStore
  let intake: PictureIntake
  let reads = Mutex(0)
  /// Keeps a reading from its end.
  private let hold: @Sendable () -> Void

  init(memory: Duration = .seconds(60), hold: @escaping @Sendable () -> Void = {}) {
    self.hold = hold
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    store = PictureStore(folder, .slides)
    intake = PictureIntake(store, memory: memory)
  }

  func ask(_ patience: Duration) -> String? {
    do {
      try intake.prepare(["/damaged.mov"], patience: patience) { _ in
        let count = self.reads.withLock {
          $0 += 1
          return $0
        }
        self.hold()
        Thread.sleep(forTimeInterval: 0.2)
        throw CommandError("Damaged \(count)")
      }
      return nil
    } catch { return error.localizedDescription }
  }
}

/// Whoever got no reason would read the file again and block the app.
@Test func everybodyWhoWaitsForADamagedFileLearnsTheReason() {
  let reasons = Mutex<[String?]>([])
  let (asked, answered) = (DispatchSemaphore(value: 0), DispatchGroup())
  let files = Damaged(hold: { for _ in 0..<4 { _ = asked.wait(timeout: .now() + 20) } })
  for _ in 0..<4 {
    answered.enter()
    Thread.detachNewThread {
      asked.signal()
      let reason = files.ask(.seconds(30))
      reasons.withLock { $0.append(reason) }
      answered.leave()
    }
  }
  #expect(answered.wait(timeout: .now() + 40) == .success)
  #expect(reasons.withLock(\.self) == Array(repeating: "Damaged 1", count: 4))
  #expect(files.reads.withLock(\.self) == 1)
}

/// The user may have repaired the file meanwhile, and nobody else would ever clear the reason away.
@Test func aReasonThatNobodyFetchesIsForgotten() async throws {
  let files = Damaged(memory: .milliseconds(100))
  #expect(files.ask(.zero)?.contains("again") == true)
  try await Task.sleep(for: .milliseconds(500))
  #expect(files.ask(.seconds(10)) == "Damaged 2")
}

/// Nobody has fetched the reason of the damaged file yet. People also show files through a link.
@Test(arguments: [false, true])
func aFileThatWasRepairedIsReadAtOnce(_ isLinked: Bool) throws {
  let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  let (file, link) = (root.appending(path: "a.txt"), root.appending(path: "link.txt"))
  try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
  let intake = PictureIntake(PictureStore(root, .slides))
  func ask(_ patience: Duration) throws {
    try intake.prepare([isLinked ? link.path : file.path], patience: patience) {
      guard try String(contentsOfFile: $0, encoding: .utf8) == "good" else {
        throw CommandError("Damaged")
      }
      return []
    }
  }
  try Data("bad".utf8).write(to: file)
  #expect(throws: CommandError.self) { try ask(.zero) }
  intake.queue.waitUntilAllOperationsAreFinished()
  try Data("good".utf8).write(to: file)
  try ask(.seconds(10))
}

/// The stage may change while the pages of a long document are still being drawn.
@Test func pagesThatAreStillBeingDrawnAreNotRemoved() throws {
  let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  let store = PictureStore(root, .slides)
  let (intake, saved, gate) = (
    PictureIntake(store), DispatchSemaphore(value: 0), DispatchSemaphore(value: 0)
  )
  let folder = root.appending(path: "slides")
  let page = folder.appending(path: "a-1.jpg")
  #expect(throws: CommandError.self) {
    try intake.prepare(["/long.pdf"], patience: .zero) { _ in
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try Data("page".utf8).write(to: page)
      saved.signal()
      gate.wait()
      return ["/slides/a-1.jpg"]
    }
  }
  #expect(saved.wait(timeout: .now() + 10) == .success)
  intake.keep(only: [])
  #expect(FileManager.default.fileExists(atPath: page.path))
  gate.signal()
}
