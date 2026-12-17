import Foundation

struct StateStore {
  let url: URL

  private static let boot: String = {
    var bytes = [CChar](repeating: 0, count: 64)
    var count = bytes.count
    guard sysctlbyname("kern.bootsessionuuid", &bytes, &count, nil, 0) == 0 else { return "" }
    return String(decoding: bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
  }()

  func load() throws -> Snapshot? {
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    let bytes = try Data(contentsOf: url)
    do { return try Snapshot.read(bytes, session: Self.boot) } catch {
      try FileManager.default.moveItem(
        at: url, to: url.appendingPathExtension("invalid-" + UUID().uuidString))
      return nil
    }
  }

  func save(_ desktop: Desktop, minimized: Set<String>, tiling: Bool = false) throws {
    let snapshot = Snapshot(
      desktop: desktop, session: Self.boot, minimized: minimized, tiling: tiling)
    try snapshot.data().write(to: url, options: .atomic)
  }
}
