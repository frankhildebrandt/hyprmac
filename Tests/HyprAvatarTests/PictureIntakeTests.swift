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

  init(memory: Duration = .seconds(60)) {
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
        Thread.sleep(forTimeInterval: 0.2)
        throw CommandError("Damaged \(count)")
      }
      return nil
    } catch { return error.localizedDescription }
  }
}

/// Whoever got no reason would read the file again and block the app.
@Test func everybodyWhoWaitsForADamagedFileLearnsTheReason() async {
  let files = Damaged()
  let reasons = await withTaskGroup(of: String?.self) { group in
    for _ in 0..<4 { group.addTask { files.ask(.seconds(10)) } }
    return await group.reduce(into: []) { $0.append($1) }
  }
  #expect(reasons == Array(repeating: "Damaged 1", count: 4))
  #expect(files.reads.withLock(\.self) == 1)
}

/// The user may have repaired the file meanwhile, and nobody else would ever clear the reason away.
@Test func aReasonThatNobodyFetchesIsForgotten() async throws {
  let files = Damaged(memory: .milliseconds(100))
  #expect(files.ask(.zero)?.contains("again") == true)
  try await Task.sleep(for: .milliseconds(500))
  #expect(files.ask(.seconds(10)) == "Damaged 2")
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
