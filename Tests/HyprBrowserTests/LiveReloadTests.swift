import Foundation
import HyprBrowserKit
import HyprConfig
import Testing

@Test @MainActor func configWatchHandlesTwoAtomicReplacementsAndSkipsIdenticalContent() async throws
{
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  let url = directory.appendingPathComponent("config.lua")
  defer { try? FileManager.default.removeItem(at: directory) }
  let watch = ConfigWatch()
  var modes: [BrowserMode] = []
  try watch.start(url) {
    if let settings = try? BrowserSettings.read(url) { modes.append(settings.mode) }
  }
  for mode in ["minimal", "minimal", "horizontal"] {
    try "option('mode','\(mode)')".write(to: url, atomically: true, encoding: .utf8)
    for _ in 0..<80 where modes.last?.rawValue != mode {
      try await Task.sleep(for: .milliseconds(25))
    }
    try await Task.sleep(for: .milliseconds(230))
  }
  #expect(modes == [.minimal, .horizontal])
}
