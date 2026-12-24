import AppKit

/// Read-only SkyLight queries. The window server owns all native Space changes.
@MainActor
struct SkyLightSpaces {
  private typealias MainConnection = @convention(c) () -> Int32
  private typealias DisplaySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
  private typealias WindowSpaces = @convention(c) (Int32, UInt32, CFArray) -> Unmanaged<CFArray>?

  /// The bits for current, other and user Spaces, which CGSInternal calls kCGSAllSpacesMask.
  private static let allSpaces: UInt32 = 0x7

  static let shared = SkyLightSpaces()

  private let connection: Int32
  private let copyDisplays: DisplaySpaces
  private let copySpaces: WindowSpaces

  private init?() {
    guard
      let library = dlopen(
        "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
      let main = dlsym(library, "SLSMainConnectionID"),
      let displays = dlsym(library, "SLSCopyManagedDisplaySpaces"),
      let spaces = dlsym(library, "SLSCopySpacesForWindows")
    else { return nil }
    connection = unsafeBitCast(main, to: MainConnection.self)()
    copyDisplays = unsafeBitCast(displays, to: DisplaySpaces.self)
    copySpaces = unsafeBitCast(spaces, to: WindowSpaces.self)
  }

  func read(displays: Set<String>) -> MissionControl? {
    guard let rows = copyDisplays(connection)?.takeRetainedValue() as? [[String: Any]] else {
      return nil
    }
    return MissionControl(rows, displays: displays, separate: NSScreen.screensHaveSeparateSpaces)
  }

  func memberships(of window: CGWindowID) -> [UInt64]? {
    let list = [NSNumber(value: window)] as CFArray
    let ids = copySpaces(connection, Self.allSpaces, list)?.takeRetainedValue() as? [NSNumber]
    return ids?.map(\.uint64Value)
  }
}
