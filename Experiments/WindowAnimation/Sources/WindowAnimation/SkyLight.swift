import CoreGraphics
import Darwin

/// Undocumented signatures for this experiment only. Resolve them on demand.
@MainActor
struct SkyLight {
  enum Operation: String, CaseIterable {
    case alpha, order, transform, move
    case transactionAlpha, transactionSystemAlpha, transactionOrder, transactionTransform,
      transactionMove
  }

  private let library: UnsafeMutableRawPointer
  private let connection: Int32
  private let id: CGWindowID
  private let origin: CGPoint
  private let parkingX: CGFloat
  private var original = CGAffineTransform.identity

  init(id: CGWindowID, origin: CGPoint, parkingX: CGFloat) {
    self.id = id
    self.origin = origin
    self.parkingX = parkingX
    let path = "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
    guard let library = dlopen(path, RTLD_LOCAL | RTLD_NOW),
      let main = dlsym(library, "SLSMainConnectionID")
    else { fail("SkyLight unavailable.") }
    self.library = library
    connection = unsafeBitCast(main, to: (@convention(c) () -> Int32).self)()
    let get: @convention(c) (Int32, CGWindowID, UnsafeMutablePointer<CGAffineTransform>) -> Int32 =
      symbol("SLSGetWindowTransform")
    guard get(connection, id, &original) == 0 else { fail("Cannot read original transform.") }
  }

  private func symbol<T>(_ name: String) -> T {
    guard let pointer = dlsym(library, name) else { fail("Unavailable: \(name)") }
    return unsafeBitCast(pointer, to: T.self)
  }

  func apply(_ operation: Operation, hide: Bool) -> String {
    let alpha: Float = hide ? 0 : 1
    let ordering: Int32 = hide ? 0 : 1
    let position = hide ? CGPoint(x: parkingX, y: origin.y) : origin
    let transform = original.translatedBy(x: origin.x - position.x, y: 0)
    switch operation {
    case .move:
      let move: @convention(c) (Int32, CGWindowID, UnsafePointer<CGPoint>) -> Int32 = symbol(
        "SLSMoveWindowWithGroup")
      var point = position
      return String(move(connection, id, &point))
    case .transactionMove:
      let move: @convention(c) (CFTypeRef, CGWindowID, CGPoint) -> Void = symbol(
        "SLSTransactionMoveWindowWithGroup")
      return transaction { move($0, id, position) }
    case .alpha:
      let set: @convention(c) (Int32, CGWindowID, Float) -> Int32 = symbol("SLSSetWindowAlpha")
      return String(set(connection, id, alpha))
    case .order:
      let order: @convention(c) (Int32, CGWindowID, Int32, CGWindowID) -> Int32 = symbol(
        "SLSOrderWindow")
      return String(order(connection, id, ordering, 0))
    case .transform:
      let set: @convention(c) (Int32, CGWindowID, CGAffineTransform) -> Int32 = symbol(
        "SLSSetWindowTransform")
      return String(set(connection, id, transform))
    case .transactionAlpha, .transactionSystemAlpha:
      let name =
        operation == .transactionAlpha
        ? "SLSTransactionSetWindowAlpha" : "SLSTransactionSetWindowSystemAlpha"
      let set: @convention(c) (CFTypeRef, CGWindowID, Float) -> Void = symbol(name)
      return transaction { set($0, id, alpha) }
    case .transactionOrder:
      let order: @convention(c) (CFTypeRef, CGWindowID, Int32, CGWindowID) -> Void = symbol(
        "SLSTransactionOrderWindow")
      return transaction { order($0, id, ordering, 0) }
    case .transactionTransform:
      let set: @convention(c) (CFTypeRef, CGWindowID, Int32, Int32, CGAffineTransform) -> Void =
        symbol("SLSTransactionSetWindowTransform")
      return transaction { set($0, id, 0, 0, transform) }
    }
  }

  private func transaction(_ update: (CFTypeRef) -> Void) -> String {
    let create: @convention(c) (Int32) -> Unmanaged<CFTypeRef>? = symbol("SLSTransactionCreate")
    let commit: @convention(c) (CFTypeRef, Int32) -> Void = symbol("SLSTransactionCommit")
    guard let transaction = create(connection)?.takeRetainedValue() else {
      fail("SkyLight transaction unavailable.")
    }
    update(transaction)
    commit(transaction, 0)
    return "submitted"
  }
}
