/// Implemented only in the native application targets. The CLI has no Sparkle dependency.
@MainActor public protocol UpdateDriver: AnyObject {
  var automatic: Bool { get set }
  var canCheck: Bool { get }
  func start() throws
  func checkInBackground()
  func check()
}

@MainActor public final class AppUpdates {
  public static let shared = AppUpdates()

  private var driver: (any UpdateDriver)?

  package var available: Bool { driver != nil }
  package var canCheck: Bool { driver?.canCheck ?? false }
  package var automatic: Bool { driver?.automatic ?? false }

  public init() {}

  public func start(_ driver: any UpdateDriver) throws {
    guard self.driver == nil else { return }
    try driver.start()
    self.driver = driver
    driver.checkInBackground()
  }

  package func perform(_ command: UpdateCommand) throws -> Message {
    guard let driver else {
      if command == .status { return ["available": false] }
      throw CommandError("No updater available")
    }
    switch command {
    case .check:
      guard driver.canCheck else { throw CommandError("Update check unavailable") }
      driver.check()
      return ["accepted": true]
    case .automatic(let enabled): driver.automatic = enabled
    case .status: break
    }
    return ["automatic": driver.automatic, "canCheck": driver.canCheck, "available": true]
  }
}
