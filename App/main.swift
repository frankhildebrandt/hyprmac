import AppKit
import HyprMacKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let arguments = Array(CommandLine.arguments.dropFirst())
if arguments == ["--fixture"] {
  Fixture.run()
} else {
  let host = HyprMacKit.Host()
  app.delegate = host
  withExtendedLifetime(host) { app.run() }
}
