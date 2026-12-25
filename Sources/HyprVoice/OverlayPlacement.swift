import Foundation

package enum OverlayPlacement {
  package static let meterSize = CGSize(width: 264, height: 54)
  package static let transcriptSize = CGSize(width: 424, height: 102)

  /// The mode button widens the meter instead of squeezing the voice bars.
  package static func meterWidth(modes: Bool) -> CGFloat {
    meterSize.width + (modes ? ModeButton.width + 9 : 0)
  }

  /// Reserve the full transcript height. A window-only fallback isn't a caret to avoid.
  package static func panels(
    for anchor: CGRect?, window: CGRect?, available: CGRect, modes: Bool = false
  ) -> (meter: CGRect, transcript: CGRect) {
    let visible = window?.intersection(available) ?? .null
    var region = visible.width >= 280 ? visible : available
    let size = CGSize(
      width: min(transcriptSize.width, region.width - 28),
      height: meterSize.height + 8 + transcriptSize.height)
    let target = anchor == window && visible.height >= size.height + 28 ? nil : anchor
    let above = region.maxY - (target?.maxY ?? region.minY)
    let below = (target?.minY ?? region.minY) - region.minY
    if max(above, below) < size.height + 26 {
      region.origin.y = available.minY
      region.size.height = available.height
    }
    let area = frame(for: target, available: region, size: size)
    let width = min(meterWidth(modes: modes), size.width)
    let meter = CGRect(
      x: area.midX - width / 2, y: area.maxY - meterSize.height, width: width,
      height: meterSize.height)
    let transcript = CGRect(
      x: area.minX, y: area.minY, width: area.width, height: transcriptSize.height)
    return (meter, transcript)
  }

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
