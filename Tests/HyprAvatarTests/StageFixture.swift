import Foundation
import Testing

@testable import HyprAvatarApp

/// The folder of the built stage. Render tests run only with it, see scripts/check-avatar-stage.sh.
let stageFiles = ProcessInfo.processInfo.environment["HYPRAVATAR_STAGE"]

/// A stage without a window that has loaded its page and shows this state.
@MainActor func loadedStage(_ state: StageState, pictures: URL? = nil) async throws -> StageView {
  let stage = StageView(files: URL(filePath: try #require(stageFiles)), pictures: pictures)
  stage.show(state)
  try await stage.waitUntilReady()
  return stage
}
