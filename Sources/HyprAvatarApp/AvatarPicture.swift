import Foundation
import HyprIPC

extension AvatarRuntime {
  /// Wait on the connection's own queue while WebKit draws, then save the picture.
  nonisolated func savedPicture() throws -> Message {
    dispatchPrecondition(condition: .notOnQueue(.main))
    let file = try waitFor(patience: 4, orThrow: CommandError("The stage did not answer")) {
      try await self.savePicture()
    }
    return ["file": file]
  }
}
