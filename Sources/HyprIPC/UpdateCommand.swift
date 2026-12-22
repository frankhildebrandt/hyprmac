/// Each app owns its schedule. Clients can request a check but never select or install a build.
package enum UpdateCommand: Equatable, Sendable {
  case check, status
  case automatic(Bool)

  package static func actions(_ domain: String) -> [Action] {
    [
      Action(domain + ".update.status", [], "Read update support and periodic check settings"),
      Action(domain + ".update.check", [], "Show the app's update check. Installation is manual."),
      Action(domain + ".update.automatic", ["enabled"], "Enable or disable daily update checks"),
    ]
  }

  package init?(_ args: [String], domain: String) throws {
    let prefix = domain + ".update."
    guard let name = args.first, name.hasPrefix(prefix) else { return nil }
    switch (name.dropFirst(prefix.count), args.count) {
    case ("status", 1): self = .status
    case ("check", 1): self = .check
    case ("automatic", 2):
      guard let enabled = Bool(args[1]) else { throw CommandError("Expected true or false") }
      self = .automatic(enabled)
    default: throw CommandError("Invalid update command")
    }
  }
}
