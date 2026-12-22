import AppKit
import HyprMacKit

let recovered = CrashRecovery.waitForRestart()
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let arguments = Array(CommandLine.arguments.dropFirst())
if arguments == ["--fixture"] || arguments == ["--fixture-displays"] {
  Fixture.run(allDisplays: arguments == ["--fixture-displays"])
} else {
  SparkleUpdates.startIfAvailable()
  let host = HyprMacKit.Host(recovered: recovered)
  app.delegate = host
  withExtendedLifetime(host) { app.run() }
}
