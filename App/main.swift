import AppKit
import HyprMacKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let arguments = Array(CommandLine.arguments.dropFirst())
if arguments == ["--fixture"] || arguments == ["--fixture-displays"] {
  Fixture.run(allDisplays: arguments == ["--fixture-displays"])
} else {
  let host = HyprMacKit.Host()
  app.delegate = host
  withExtendedLifetime(host) { app.run() }
}
