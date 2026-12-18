import HyprConfig

struct HostDiagnostics {
  var configError = ""
  var failure: String?

  mutating func commandFailed(_ args: [String], message: String) {
    guard args != ["config.reload"] else { return }
    failure = message
  }

  func notices(waitingForDisplays: Bool, text: AppText) -> [(title: String, detail: String?)] {
    var result: [(String, String?)] = []
    if !configError.isEmpty {
      result.append((text("Configuration error") + " · " + configError.prefix(72), configError))
    }
    if waitingForDisplays {
      result.append((text("Waiting for a stable display configuration"), nil))
    } else if let failure, !failure.isEmpty {
      result.append((text("Operation failed") + " · " + failure.prefix(72), failure))
    }
    return result
  }
}
