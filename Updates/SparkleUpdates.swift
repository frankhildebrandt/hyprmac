import AppKit
import HyprIPC
import Sparkle

/// Only distributed bundles have a feed. Keep test sessions and local builds offline.
@MainActor final class SparkleUpdates: UpdateDriver {
  static func startIfAvailable() {
    guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") is String,
      ProcessInfo.processInfo.environment["HYPRMAC_TEST_SESSION"] == nil
    else { return }
    _ = NSApplication.shared
    do {
      try AppUpdates.shared.start(SparkleUpdates())
    } catch {
      NSLog("Unable to start Sparkle: %@", error.localizedDescription)
    }
  }

  private let controller = SPUStandardUpdaterController(
    startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)

  var automatic: Bool {
    get { controller.updater.automaticallyChecksForUpdates }
    set { controller.updater.automaticallyChecksForUpdates = newValue }
  }
  var canCheck: Bool { controller.updater.canCheckForUpdates }

  func start() throws { try controller.updater.start() }
  func checkInBackground() { controller.updater.checkForUpdatesInBackground() }
  func check() { controller.checkForUpdates(nil) }
}
