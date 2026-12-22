import Foundation

package enum OverlayPlacement {
  package static func appKitRect(_ bounds: CGRect, primaryHeight: CGFloat) -> CGRect {
    CGRect(
      x: bounds.minX, y: primaryHeight - bounds.maxY, width: bounds.width, height: bounds.height)
  }

  package static func frame(
    for anchor: CGRect?, available: CGRect, size: CGSize
  ) -> CGRect {
    let safe = available.insetBy(dx: 14, dy: 14)
    let target = anchor ?? CGRect(x: safe.midX, y: safe.minY + 36, width: 0, height: 0)
    let x = min(max(safe.minX, target.midX - size.width / 2), safe.maxX - size.width)
    let above = target.maxY + 12
    let below = target.minY - size.height - 12
    let y = above + size.height <= safe.maxY ? above : max(safe.minY, below)
    return CGRect(
      x: x.rounded(), y: min(y, safe.maxY - size.height).rounded(),
      width: size.width, height: size.height)
  }
}
